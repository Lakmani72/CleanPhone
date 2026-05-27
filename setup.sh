#!/bin/bash
# CleanPhone iOS App - Project Setup Script
# Run this on macOS with Xcode 15+ installed

echo "Setting up CleanPhone iOS App..."
echo ""

APP_DIR=~/CleanPhone

# Create directory structure
mkdir -p "$APP_DIR"
mkdir -p "$APP_DIR/CleanPhone/Views"
mkdir -p "$APP_DIR/CleanPhone/ViewModels"
mkdir -p "$APP_DIR/CleanPhone/Services"
mkdir -p "$APP_DIR/CleanPhone/Models"
mkdir -p "$APP_DIR/CleanPhone/Assets.xcassets"

echo "✓ Directories created"

# Instructions
cat << 'EOF'

=========================================
 CleanPhone - iOS App Setup Instructions
=========================================

This app helps you:
  • Find and remove duplicate photos
  • Find and remove duplicate videos
  • Find and remove duplicate files (Downloads, Desktop, Documents)
  • Clear app cache and temporary files
  • Monitor device storage

PREREQUISITES:
  - macOS with Xcode 15.0+ installed
  - iOS 17.0+ device or simulator
  - Apple Developer account (free or paid)

SETUP STEPS:

1. Open Xcode on your Mac
2. Select File → New → Project
3. Choose iOS → App → Next
4. Configure:
   - Product Name: CleanPhone
   - Team: (your team)
   - Organization Identifier: com.cleanphone
   - Interface: SwiftUI
   - Language: Swift
   - Minimum Deployment: iOS 17.0
   - Uncheck all checkboxes
5. Choose the ~/CleanPhone/ folder and create
6. Replace the generated files with the provided source files:

   CleanPhone/CleanPhoneApp.swift
   CleanPhone/ContentView.swift
   CleanPhone/Info.plist
   CleanPhone/Views/*.swift
   CleanPhone/ViewModels/*.swift
   CleanPhone/Services/*.swift
   CleanPhone/Models/*.swift

7. Add the files to the Xcode project:
   - Right-click CleanPhone folder in Xcode
   - "Add Files to CleanPhone..."
   - Select all the .swift files
   - Ensure "Copy items if needed" is CHECKED
   - Click Add

8. Configure Info.plist:
   - The provided Info.plist already has:
     • NSPhotoLibraryUsageDescription
       "CleanPhone needs access to your photo library to find and
        delete duplicate photos and videos."
   
9. Build & Run:
   - Select your device/simulator
   - Press Cmd+R to build and run
   - Grant photo library access when prompted

=========================================
 PROJECT STRUCTURE:
=========================================

CleanPhone/
├── CleanPhone.xcodeproj/           # Xcode project
├── CleanPhone/
│   ├── CleanPhoneApp.swift         # App entry point
│   ├── ContentView.swift           # Main tab view
│   ├── Info.plist                  # App configuration
│   ├── Views/
│   │   ├── DashboardView.swift     # Home screen with scan
│   │   ├── DuplicatePhotosView.swift  # Photo duplicates
│   │   ├── DuplicateVideosView.swift  # Video duplicates
│   │   ├── DuplicateFilesView.swift   # File duplicates
│   │   └── CacheToolsView.swift    # Cache cleaning & tips
│   ├── ViewModels/
│   │   └── ScanManager.swift       # State and business logic
│   ├── Services/
│   │   ├── PhotoAnalysisService.swift  # Photo hash & dup detection
│   │   ├── VideoAnalysisService.swift  # Video frame analysis
│   │   └── FileAnalysisService.swift   # File hash & cache
│   ├── Models/
│   │   ├── DuplicateItem.swift     # Data models
│   │   └── ScanProgress.swift      # Scan state model
│   └── Assets.xcassets/

=========================================
 HOW TO USE THE APP:
=========================================

1. DASHBOARD
   • Tap "Start Full Scan" to scan everything
   • View storage overview and reclaimable space
   • Quick actions: Clear Cache, Scan Photos, Scan Files

2. DUPLICATE PHOTOS
   • View groups of similar/identical photos
   • Select groups to delete
   • Keeps the most recent photo, removes duplicates
   • Uses perceptual hashing (pHash) for accuracy

3. DUPLICATE VIDEOS
   • View groups of duplicate videos
   • Compares a mid-point keyframe for similarity
   • Select and delete with one tap

4. DUPLICATE FILES
   • Scans Downloads, Desktop, Documents
   • Uses SHA-256 hash for exact match
   • Shows file locations and sizes

5. SPEED UP (Cache Tools)
   • Clear app cache and temp files
   • View device storage breakdown
   • Tips for additional speed improvements
   • Storage usage bar with color coding

=========================================
 PRIVACY & DATA:
=========================================

  • All processing is done ON-DEVICE
  • No data is sent to any server
  • No analytics or tracking
  • Photo library access is used ONLY for scanning
  • Deletions require explicit user confirmation

=========================================

EOF

echo "Setup instructions written to terminal above."
echo ""
echo "To build the app, follow the SETUP STEPS on your Mac with Xcode."
