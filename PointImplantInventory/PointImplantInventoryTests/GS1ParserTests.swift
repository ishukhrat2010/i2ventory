//
//  GS1ParserTests.swift
//  PointImplantInventoryTests
//
//  Created by Shawn Ismailov on 9/12/25.
//

import XCTest
@testable import PointImplantInventory

final class GS1ParserTests: XCTestCase {
    
    // MARK: - Valid Test Cases
    
    func testParseStandardWithFNC1() throws {
        let input = "01123456789012311024010110LOT-007"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "LOT-007")
        XCTAssertNotNil(result.productionDate)
        XCTAssertEqual(result.formattedProductionDate, "2024-01-01")
    }
    
    func testParseWithParentheses() throws {
        let input = "(01)08812345678901(10)A1B2C3\u{1D}(11)240731"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "08812345678901")
        XCTAssertEqual(result.lotNumber, "A1B2C3")
        XCTAssertNotNil(result.productionDate)
        XCTAssertEqual(result.formattedProductionDate, "2024-07-31")
    }
    
    func testParseOutOfOrderAIs() throws {
        let input = "(01)00012345678905(11)250101(10)BATCH42"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "00012345678905")
        XCTAssertEqual(result.lotNumber, "BATCH42")
        XCTAssertNotNil(result.productionDate)
        XCTAssertEqual(result.formattedProductionDate, "2025-01-01")
    }
    
    func testParseLongLotNumber() throws {
        let input = "011234567890123110VERY-LONG-LOT-NUMBER-12345"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "VERY-LONG-LOT-NUMBER-12345")
        XCTAssertNil(result.productionDate)
    }
    
    func testParseWithoutProductionDate() throws {
        let input = "011234567890123110LOT123"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "LOT123")
        XCTAssertNil(result.productionDate)
    }
    
    func testParseWithLeadingZerosInLot() throws {
        let input = "011234567890123110000123"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "000123")
        XCTAssertNil(result.productionDate)
    }
    
    func testParseWithSpacesInLot() throws {
        let input = "011234567890123110 LOT 123 "
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, " LOT 123 ")
        XCTAssertNil(result.productionDate)
    }
    
    func testParseYearBoundary1980() throws {
        let input = "011234567890123110LOT12311800101"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "LOT123")
        XCTAssertNotNil(result.productionDate)
        XCTAssertEqual(result.formattedProductionDate, "1980-01-01")
    }
    
    func testParseYearBoundary2079() throws {
        let input = "011234567890123110LOT12311791231"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "LOT123")
        XCTAssertNotNil(result.productionDate)
        XCTAssertEqual(result.formattedProductionDate, "2079-12-31")
    }
    
    func testParseMultipleOccurrencesTakesFirst() throws {
        let input = "011234567890123110FIRST110SECOND"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "FIRST")
        XCTAssertNil(result.productionDate)
    }
    
    // MARK: - Invalid Test Cases
    
    func testParseMissingGTIN() {
        let input = "10LOT123"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .missingGTIN)
        }
    }
    
    func testParseInvalidGTINLength13() {
        let input = "01123456789012310LOT123"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidGTINLength)
        }
    }
    
    func testParseInvalidGTINLength15() {
        let input = "0112345678901234510LOT123"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidGTINLength)
        }
    }
    
    func testParseInvalidGTINFormat() {
        let input = "01123456789012A10LOT123"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidGTINFormat)
        }
    }
    
    func testParseInvalidProductionDateLength5() {
        let input = "011234567890123110LOT1231124010"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidProductionDateLength)
        }
    }
    
    func testParseInvalidProductionDateLength7() {
        let input = "011234567890123110LOT12311240101"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidProductionDateLength)
        }
    }
    
    func testParseInvalidProductionDateFormat() {
        let input = "011234567890123110LOT1231124010A"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidProductionDateFormat)
        }
    }
    
    func testParseInvalidProductionDateInvalidMonth() {
        let input = "011234567890123110LOT12311130101"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidProductionDateFormat)
        }
    }
    
    func testParseInvalidProductionDateInvalidDay() {
        let input = "011234567890123110LOT12311240332"
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .invalidProductionDateFormat)
        }
    }
    
    // MARK: - Edge Cases
    
    func testParseEmptyString() {
        let input = ""
        
        XCTAssertThrowsError(try GS1Parser.parse(raw: input)) { error in
            XCTAssertTrue(error is GS1ParseError)
            XCTAssertEqual(error as? GS1ParseError, .missingGTIN)
        }
    }
    
    func testParseOnlyGTIN() throws {
        let input = "0112345678901231"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "")
        XCTAssertNil(result.productionDate)
    }
    
    func testParseWithOnlyProductionDate() throws {
        let input = "011234567890123111240101"
        let result = try GS1Parser.parse(raw: input)
        
        XCTAssertEqual(result.gtin, "12345678901231")
        XCTAssertEqual(result.lotNumber, "")
        XCTAssertNotNil(result.productionDate)
        XCTAssertEqual(result.formattedProductionDate, "2024-01-01")
    }
}
