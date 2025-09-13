# Point Implant Inventory

A native iOS app built with Swift/SwiftUI that scans GS1 2D barcodes (DataMatrix), parses Application Identifiers (AIs), and logs inventory operations — all offline, without a backend.

## Features

- **GS1 Barcode Scanning**: Scans DataMatrix barcodes using VisionKit (iOS 16+) with AVFoundation fallback
- **GS1 Parsing**: Extracts GTIN (01), Production Date (11), and Lot Number (10) from barcodes
- **Offline Operation**: No internet connection required
- **Core Data Storage**: Local SQLite database with background context support
- **CSV Import/Export**: Import GTIN catalog and export operations
- **Warehouse Management**: Create and manage multiple warehouses
- **Inventory Operations**: Track scanning sessions with detailed item records

## Requirements

- iOS 16.0+
- Xcode 15.0+
- Physical device for camera testing (Simulator cannot access camera)

## Installation

1. Clone the repository
2. Open `PointImplantInventory.xcodeproj` in Xcode
3. Select your development team in project settings
4. Build and run on a physical device

## Usage

### First Launch

On first launch, the app will automatically import a sample GTIN catalog from the bundled `gtin_catalog.csv` file.

### Creating Operations

1. Tap the "+" button on the home screen
2. Enter an operation name
3. Select a warehouse
4. Tap "Continue" to start scanning

### Scanning Items

1. Point the camera at a GS1 DataMatrix barcode
2. The app will parse the barcode and show a bottom sheet
3. Review the parsed data and adjust quantity if needed
4. Tap "Save & Scan Next" to continue or "Cancel" to dismiss

### Managing Warehouses

1. Go to Settings
2. In the Warehouses section, tap "Add Warehouse"
3. Enter a name and optionally set as default
4. Edit or delete warehouses as needed

### Importing GTIN Catalog

1. Go to Settings
2. In the GTIN Catalog section, tap "Import Catalog CSV"
3. Select a CSV file with the format: `GTIN,Ref`
4. The app will replace the existing catalog with the new data

### Exporting Operations

1. Go to Settings
2. Tap "Export Operations"
3. Select an operation to export
4. Share the generated CSV file

## CSV Format Requirements

### GTIN Catalog Import

The CSV file must have the following format:
```csv
ref_code,product_name,product_group,gtin
POF3507,POF3507 SLA Fixture,SMII Fixture,08800011210014
POF3508,POF3508 SLA Fixture,SMII Fixture,08800011210021
```

- **ref_code**: Reference code for the item
- **product_name**: Human-readable product name (optional)
- **product_group**: Product category/group (optional)
- **gtin**: 14-digit Global Trade Item Number

### Operation Export

Exported CSV files include the following columns:
- `operation_name`: Name of the operation
- `created_at_iso`: ISO 8601 timestamp
- `warehouse`: Warehouse name
- `gtin`: 14-digit GTIN
- `ref_code`: Reference code (if found in catalog)
- `product_name`: Product name (if found in catalog)
- `product_group`: Product group (if found in catalog)
- `lot_number`: Lot number from barcode
- `production_date_iso`: Production date in ISO 8601 format
- `quantity`: Scanned quantity

## GS1 Barcode Support

The app supports GS1 DataMatrix barcodes with the following Application Identifiers:

- **(01) GTIN**: 14-digit Global Trade Item Number (required)
- **(10) Lot Number**: Variable length lot/batch number
- **(11) Production Date**: 6-digit date in YYMMDD format

### Supported Formats

The parser accepts both strict GS1 format with FNC1 separators and human-readable format with parentheses:

- `011234567890123110LOT12311800101` (strict format)
- `(01)12345678901231(10)LOT123(11)800101` (human-readable format)

## Architecture

### Core Components

- **GS1Parser**: Pure Swift parser for GS1 barcodes with comprehensive unit tests
- **GTINCatalogService**: Manages CSV import and in-memory lookup for fast GTIN resolution
- **ScannerService**: Handles camera permissions and provides VisionKit/AVFoundation scanner
- **CoreDataStack**: Core Data stack with background context support

### Data Model

- **Warehouse**: Storage locations with default designation
- **Operation**: Scanning sessions with associated items
- **ScanItem**: Individual scanned items with GS1 data
- **GTINCatalog**: Reference code lookup table

## Testing

The app includes comprehensive unit tests for the GS1 parser covering:

- Valid barcode formats (with/without parentheses, out-of-order AIs)
- Invalid formats (missing GTIN, wrong lengths, invalid dates)
- Edge cases (empty strings, year boundaries, duplicate AIs)

Run tests with `Cmd+U` in Xcode.

## Known Limitations

- **Simulator Testing**: Camera functionality cannot be tested in the iOS Simulator
- **Device Requirements**: Requires a physical device with camera for full functionality
- **Barcode Types**: Currently supports only GS1 DataMatrix barcodes
- **Offline Only**: No cloud sync or backend integration

## Troubleshooting

### Camera Permission Issues

If camera access is denied:
1. Go to iOS Settings > Privacy & Security > Camera
2. Find "Point Implant Inventory" and enable access
3. Restart the app

### CSV Import Issues

- Ensure CSV file has proper headers: `ref_code,product_name,product_group,gtin`
- Check that GTIN values are exactly 14 digits
- Verify file encoding is UTF-8

### Performance

- Large CSV imports (>1000 rows) may take a few seconds
- The app uses background contexts for data operations to maintain UI responsiveness

## Development

### Adding New Features

1. Follow the existing architecture patterns
2. Add unit tests for new parsing logic
3. Update Core Data model with lightweight migrations
4. Test on physical devices

### Dependencies

- **CodableCSV**: For CSV parsing and generation
- **VisionKit**: For modern barcode scanning (iOS 16+)
- **AVFoundation**: For camera access and fallback scanning

## License

This project is proprietary software. All rights reserved.

## Support

For technical support or feature requests, please contact the development team.
