//
//  GS1Parser.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import Foundation

/// Represents a parsed GS1 barcode with extracted Application Identifiers
struct ParsedGS1 {
    let gtin: String        // (01) - 14 digits
    let lotNumber: String   // (10) - variable length
    let productionDate: Date? // (11) - YYMMDD format
}

/// Error types for GS1 parsing failures
enum GS1ParseError: Error, LocalizedError {
    case missingGTIN
    case invalidGTINLength
    case invalidGTINFormat
    case invalidProductionDateLength
    case invalidProductionDateFormat
    
    var errorDescription: String? {
        switch self {
        case .missingGTIN:
            return "GTIN (01) is required but not found"
        case .invalidGTINLength:
            return "GTIN must be exactly 14 digits"
        case .invalidGTINFormat:
            return "GTIN must contain only numeric characters"
        case .invalidProductionDateLength:
            return "Production date (11) must be exactly 6 digits"
        case .invalidProductionDateFormat:
            return "Production date (11) must be in YYMMDD format"
        }
    }
}

/// Parser for GS1 barcodes that extracts Application Identifiers (01), (10), and (11)
struct GS1Parser {
    
    /// FNC1 group separator character (ASCII 29)
    private static let fnc1Separator = "\u{1D}"
    
    /// Parse a raw GS1 barcode string and extract Application Identifiers
    /// - Parameter raw: Raw string from barcode scanner
    /// - Returns: ParsedGS1 with extracted data
    /// - Throws: GS1ParseError for various parsing failures
    static func parse(raw: String) throws -> ParsedGS1 {
        // Normalize the input by removing parentheses and handling FNC1 separators
        let normalized = normalizeInput(raw)
        
        // Extract Application Identifiers
        let ais = extractApplicationIdentifiers(from: normalized)
        
        // Validate and extract GTIN (01) - required
        guard let gtin = ais["01"] else {
            throw GS1ParseError.missingGTIN
        }
        
        // Validate GTIN format and length
        guard gtin.count == 14 else {
            throw GS1ParseError.invalidGTINLength
        }
        
        guard gtin.allSatisfy({ $0.isNumber }) else {
            throw GS1ParseError.invalidGTINFormat
        }
        
        // Extract lot number (10) - required
        let lotNumber = ais["10"] ?? ""
        
        // Extract and parse production date (11) - optional
        var productionDate: Date?
        if let dateString = ais["11"] {
            productionDate = try parseProductionDate(dateString)
        }
        
        return ParsedGS1(
            gtin: gtin,
            lotNumber: lotNumber,
            productionDate: productionDate
        )
    }
    
    /// Normalize input string by removing parentheses and handling FNC1 separators
    private static func normalizeInput(_ input: String) -> String {
        // Remove parentheses and replace with FNC1 separators for consistent parsing
        var normalized = input
            .replacingOccurrences(of: "(", with: Self.fnc1Separator)
            .replacingOccurrences(of: ")", with: Self.fnc1Separator)
        
        // Clean up multiple consecutive FNC1 separators
        while normalized.contains(Self.fnc1Separator + Self.fnc1Separator) {
            normalized = normalized.replacingOccurrences(of: Self.fnc1Separator + Self.fnc1Separator, with: Self.fnc1Separator)
        }
        
        return normalized
    }
    
    /// Extract Application Identifiers from normalized string
    private static func extractApplicationIdentifiers(from input: String) -> [String: String] {
        var ais: [String: String] = [:]
        let components = input.components(separatedBy: Self.fnc1Separator)
        
        for component in components {
            guard !component.isEmpty else { continue }
            
            // Look for 2-digit AI codes at the beginning
            if component.count >= 2 {
                let aiCode = String(component.prefix(2))
                if aiCode.allSatisfy({ $0.isNumber }) {
                    let value = String(component.dropFirst(2))
                    // Only take the first occurrence of each AI
                    if ais[aiCode] == nil {
                        ais[aiCode] = value
                    }
                }
            }
        }
        
        return ais
    }
    
    /// Parse production date from YYMMDD format
    private static func parseProductionDate(_ dateString: String) throws -> Date {
        guard dateString.count == 6 else {
            throw GS1ParseError.invalidProductionDateLength
        }
        
        guard dateString.allSatisfy({ $0.isNumber }) else {
            throw GS1ParseError.invalidProductionDateFormat
        }
        
        let yearString = String(dateString.prefix(2))
        let monthString = String(dateString.dropFirst(2).prefix(2))
        let dayString = String(dateString.suffix(2))
        
        guard let year = Int(yearString),
              let month = Int(monthString),
              let day = Int(dayString) else {
            throw GS1ParseError.invalidProductionDateFormat
        }
        
        // Convert 2-digit year to 4-digit year
        // 00-79 -> 20YY, 80-99 -> 19YY
        let fullYear = year <= 79 ? 2000 + year : 1900 + year
        
        var dateComponents = DateComponents()
        dateComponents.year = fullYear
        dateComponents.month = month
        dateComponents.day = day
        
        guard let date = Calendar.current.date(from: dateComponents) else {
            throw GS1ParseError.invalidProductionDateFormat
        }
        
        return date
    }
}

// MARK: - Date Formatting Extension

extension ParsedGS1 {
    /// Formatted production date string in YYYY-MM-DD format
    var formattedProductionDate: String? {
        guard let productionDate = productionDate else { return nil }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: productionDate)
    }
}
