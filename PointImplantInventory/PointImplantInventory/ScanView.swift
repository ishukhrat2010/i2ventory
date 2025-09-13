//
//  ScanView.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import CoreData
import UIKit

struct ScanView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var catalogService: GTINCatalogService
    
    let operation: Operation
    
    @StateObject private var scannerService = ScannerService()
    @State private var isScanning = false
    @State private var showingItemSheet = false
    @State private var scannedData: ParsedGS1?
    @State private var quantity = 1
    @State private var lastScannedPayload = ""
    @State private var lastScanTime = Date.distantPast
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Scanner View
                if scannerService.hasPermission {
                    ScannerView(
                        onBarcodeScanned: handleBarcodeScanned,
                        isScanning: $isScanning
                    )
                    .ignoresSafeArea()
                } else if scannerService.permissionDenied {
                    permissionDeniedView
                } else {
                    permissionRequestView
                }
                
                // Overlay UI
                VStack {
                    HStack {
                        Spacer()
                        Button("Finish") {
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .padding()
                    }
                    Spacer()
                }
            }
            .navigationBarHidden(true)
            .onAppear {
                Task {
                    await scannerService.requestCameraPermission()
                    if scannerService.hasPermission {
                        isScanning = true
                    }
                }
            }
            .onDisappear {
                isScanning = false
                scannerService.stopScanning()
            }
            .sheet(isPresented: $showingItemSheet) {
                if let scannedData = scannedData {
                    ScanItemSheet(
                        scannedData: scannedData,
                        quantity: $quantity,
                        onSave: saveScanItem,
                        onCancel: { showingItemSheet = false }
                    )
                }
            }
        }
    }
    
    private var permissionRequestView: some View {
        VStack(spacing: 20) {
            Image(systemName: "camera")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("Camera Permission Required")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Camera access is required to scan GS1 barcodes")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Grant Permission") {
                Task {
                    await scannerService.requestCameraPermission()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
    
    private var permissionDeniedView: some View {
        VStack(spacing: 20) {
            Image(systemName: "camera.fill")
                .font(.system(size: 60))
                .foregroundColor(.red)
            
            Text("Camera Access Denied")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Please enable camera access in Settings to scan barcodes")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Open Settings") {
                if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settingsURL)
                }
            }
            .buttonStyle(.borderedProminent)
            
            Button("Cancel") {
                dismiss()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
    
    private func handleBarcodeScanned(_ payload: String) {
        // Throttle duplicate reads (ignore identical payload for 1.5s)
        let now = Date()
        if payload == lastScannedPayload && now.timeIntervalSince(lastScanTime) < 1.5 {
            return
        }
        
        lastScannedPayload = payload
        lastScanTime = now
        
        do {
            let parsed = try GS1Parser.parse(raw: payload)
            scannedData = parsed
            quantity = 1
            showingItemSheet = true
            
            // Haptic feedback
            let impactFeedback = UIImpactFeedbackGenerator(style: .light)
            impactFeedback.impactOccurred()
        } catch {
            print("Failed to parse GS1 barcode: \(error)")
        }
    }
    
    private func saveScanItem() {
        guard let scannedData = scannedData else { return }
        
        // Lookup reference code
        let refCode = catalogService.lookupRefCode(for: scannedData.gtin)
        
        // Create scan item
        let scanItem = ScanItem(context: viewContext)
        scanItem.id = UUID()
        scanItem.gtin = scannedData.gtin
        scanItem.refCode = refCode
        scanItem.lotNumber = scannedData.lotNumber
        scanItem.productionDate = scannedData.productionDate
        scanItem.quantity = Int16(quantity)
        scanItem.operation = operation
        
        do {
            try viewContext.save()
            showingItemSheet = false
            
            // Haptic feedback
            let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
            impactFeedback.impactOccurred()
        } catch {
            let nsError = error as NSError
            fatalError("Unresolved error \(nsError), \(nsError.userInfo)")
        }
    }
}

struct ScanItemSheet: View {
    let scannedData: ParsedGS1
    @Binding var quantity: Int
    let onSave: () -> Void
    let onCancel: () -> Void
    
    @EnvironmentObject private var catalogService: GTINCatalogService
    
    private var catalogEntry: GTINCatalog? {
        catalogService.lookupCatalogEntry(for: scannedData.gtin)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Scanned Data") {
                    HStack {
                        Text("GTIN")
                        Spacer()
                        Text(scannedData.gtin)
                            .font(.system(.body, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Ref Code")
                        Spacer()
                        Text(catalogEntry?.refCode ?? "Not found")
                            .foregroundColor(.secondary)
                    }
                    
                    if let productName = catalogEntry?.productName, !productName.isEmpty {
                        HStack {
                            Text("Product Name")
                            Spacer()
                            Text(productName)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if let productGroup = catalogEntry?.productGroup, !productGroup.isEmpty {
                        HStack {
                            Text("Product Group")
                            Spacer()
                            Text(productGroup)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    HStack {
                        Text("Lot Number")
                        Spacer()
                        Text(scannedData.lotNumber)
                            .foregroundColor(.secondary)
                    }
                    
                    if let productionDate = scannedData.formattedProductionDate {
                        HStack {
                            Text("Production Date")
                            Spacer()
                            Text(productionDate)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                Section("Quantity") {
                    HStack {
                        Text("Quantity")
                        Spacer()
                        Stepper(value: $quantity, in: 1...999) {
                            Text("\(quantity)")
                                .frame(minWidth: 30)
                        }
                    }
                }
            }
            .navigationTitle("Scan Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onCancel()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save & Scan Next") {
                        onSave()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}

#Preview {
    let context = CoreDataStack.preview.container.viewContext
    let operation = Operation(context: context)
    operation.id = UUID()
    operation.name = "Test Operation"
    operation.createdAt = Date()
    
    return ScanView(operation: operation)
        .environment(\.managedObjectContext, context)
        .environmentObject(GTINCatalogService(persistentContainer: CoreDataStack.preview.container))
}
