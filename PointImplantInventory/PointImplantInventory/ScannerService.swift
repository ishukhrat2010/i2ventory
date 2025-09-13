//
//  ScannerService.swift
//  PointImplantInventory
//
//  Created by Shawn Ismailov on 9/12/25.
//

import SwiftUI
import VisionKit
import AVFoundation
import UIKit

/// Service for barcode scanning with VisionKit/AVFoundation fallback
@MainActor
class ScannerService: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var isScanning = false
    @Published var hasPermission = false
    @Published var permissionDenied = false
    
    // MARK: - Private Properties
    
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var onBarcodeScanned: ((String) -> Void)?
    
    // MARK: - Public Methods
    
    /// Check if VisionKit DataScannerViewController is available
    var isVisionKitAvailable: Bool {
        if #available(iOS 16.0, *) {
            return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        }
        return false
    }
    
    /// Request camera permission
    func requestCameraPermission() async {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        
        switch status {
        case .authorized:
            hasPermission = true
            permissionDenied = false
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            hasPermission = granted
            permissionDenied = !granted
        case .denied, .restricted:
            hasPermission = false
            permissionDenied = true
        @unknown default:
            hasPermission = false
            permissionDenied = true
        }
    }
    
    /// Start scanning with VisionKit (iOS 16+)
    @available(iOS 16.0, *)
    func startVisionKitScanning(onBarcodeScanned: @escaping (String) -> Void) {
        self.onBarcodeScanned = onBarcodeScanned
        isScanning = true
    }
    
    /// Start scanning with AVFoundation (fallback)
    func startAVFoundationScanning(onBarcodeScanned: @escaping (String) -> Void) {
        self.onBarcodeScanned = onBarcodeScanned
        setupAVFoundationSession()
        isScanning = true
    }
    
    /// Stop scanning
    func stopScanning() {
        isScanning = false
        captureSession?.stopRunning()
        captureSession = nil
        previewLayer = nil
    }
    
    // MARK: - Private Methods
    
    private func setupAVFoundationSession() {
        guard hasPermission else { return }
        
        let session = AVCaptureSession()
        self.captureSession = session
        
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else { return }
        let videoInput: AVCaptureDeviceInput
        
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            return
        }
        
        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            return
        }
        
        let metadataOutput = AVCaptureMetadataOutput()
        
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.dataMatrix]
        } else {
            return
        }
        
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        self.previewLayer = previewLayer
        
        session.startRunning()
    }
}

// MARK: - AVCaptureMetadataOutputObjectsDelegate

extension ScannerService: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard isScanning,
              let metadataObject = metadataObjects.first,
              let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
              let stringValue = readableObject.stringValue else {
            return
        }
        
        // Throttle duplicate reads
        DispatchQueue.main.async {
            self.onBarcodeScanned?(stringValue)
        }
    }
}

// MARK: - SwiftUI Scanner View

struct ScannerView: UIViewControllerRepresentable {
    let onBarcodeScanned: (String) -> Void
    @Binding var isScanning: Bool
    
    func makeUIViewController(context: Context) -> UIViewController {
        if #available(iOS 16.0, *), DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
            return VisionKitScannerViewController(onBarcodeScanned: onBarcodeScanned, isScanning: $isScanning)
        } else {
            return AVFoundationScannerViewController(onBarcodeScanned: onBarcodeScanned, isScanning: $isScanning)
        }
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        // No updates needed
    }
}

// MARK: - VisionKit Scanner (iOS 16+)

@available(iOS 16.0, *)
class VisionKitScannerViewController: UIViewController {
    private let onBarcodeScanned: (String) -> Void
    private let isScanning: Binding<Bool>
    private var dataScannerViewController: DataScannerViewController?
    
    init(onBarcodeScanned: @escaping (String) -> Void, isScanning: Binding<Bool>) {
        self.onBarcodeScanned = onBarcodeScanned
        self.isScanning = isScanning
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupDataScanner()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if isScanning.wrappedValue {
            startScanning()
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopScanning()
    }
    
    private func setupDataScanner() {
        guard DataScannerViewController.isSupported && DataScannerViewController.isAvailable else {
            return
        }
        
        let dataScannerViewController = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.dataMatrix])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        
        dataScannerViewController.delegate = self
        self.dataScannerViewController = dataScannerViewController
        
        addChild(dataScannerViewController)
        view.addSubview(dataScannerViewController.view)
        dataScannerViewController.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            dataScannerViewController.view.topAnchor.constraint(equalTo: view.topAnchor),
            dataScannerViewController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dataScannerViewController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dataScannerViewController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        dataScannerViewController.didMove(toParent: self)
    }
    
    private func startScanning() {
        try? dataScannerViewController?.startScanning()
    }
    
    private func stopScanning() {
        dataScannerViewController?.stopScanning()
    }
}

@available(iOS 16.0, *)
extension VisionKitScannerViewController: DataScannerViewControllerDelegate {
    func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
        switch item {
        case .barcode(let barcode):
            onBarcodeScanned(barcode.payloadStringValue ?? "")
        default:
            break
        }
    }
}

// MARK: - AVFoundation Scanner (Fallback)

class AVFoundationScannerViewController: UIViewController {
    private let onBarcodeScanned: (String) -> Void
    private let isScanning: Binding<Bool>
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    
    init(onBarcodeScanned: @escaping (String) -> Void, isScanning: Binding<Bool>) {
        self.onBarcodeScanned = onBarcodeScanned
        self.isScanning = isScanning
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupCaptureSession()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if isScanning.wrappedValue {
            startScanning()
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopScanning()
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }
    
    private func setupCaptureSession() {
        let session = AVCaptureSession()
        self.captureSession = session
        
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else { return }
        let videoInput: AVCaptureDeviceInput
        
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            return
        }
        
        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            return
        }
        
        let metadataOutput = AVCaptureMetadataOutput()
        
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.dataMatrix]
        } else {
            return
        }
        
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        self.previewLayer = previewLayer
        
        view.layer.addSublayer(previewLayer)
    }
    
    private func startScanning() {
        captureSession?.startRunning()
    }
    
    private func stopScanning() {
        captureSession?.stopRunning()
    }
}

extension AVFoundationScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard isScanning.wrappedValue,
              let metadataObject = metadataObjects.first,
              let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
              let stringValue = readableObject.stringValue else {
            return
        }
        
        onBarcodeScanned(stringValue)
    }
}
