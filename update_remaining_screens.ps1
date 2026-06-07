# PowerShell script to replace blue colors in remaining screens

$files = @(
    "lib/screens/dashboard_screen.dart",
    "lib/screens/listings_screen.dart",
    "lib/screens/enhanced_create_listing_screen.dart",
    "lib/screens/messaging_screen.dart",
    "lib/screens/settings_screen.dart",
    "lib/screens/profile_screen.dart"
)

foreach ($file in $files) {
    if (Test-Path $file) {
        Write-Host "Updating $file..."
        
        # Read file content
        $content = Get-Content $file -Raw
        
        # Replace blue color codes with AppColors.secondary
        $content = $content -replace 'Color\(0xFF3B82F6\)', 'AppColors.secondary'
        $content = $content -replace 'Color\(0xFF2563EB\)', 'AppColors.secondaryDark'
        $content = $content -replace 'Color\(0xFF2196F3\)', 'AppColors.secondary'
        $content = $content -replace 'Color\(0xFF7C3AED\)', 'AppColors.secondaryDark'
        
        # Replace Colors.blue references
        $content = $content -replace 'Colors\.blue\[50\]!?', 'AppColors.secondary.withOpacity(0.1)'
        $content = $content -replace 'Colors\.blue\[100\]!?', 'AppColors.secondary.withOpacity(0.2)'
        $content = $content -replace 'Colors\.blue\[200\]!?', 'AppColors.secondary.withOpacity(0.3)'
        $content = $content -replace 'Colors\.blue\[300\]!?', 'AppColors.secondary.withOpacity(0.5)'
        $content = $content -replace 'Colors\.blue\[400\]!?', 'AppColors.secondary.withOpacity(0.7)'
        $content = $content -replace 'Colors\.blue(?!\[)', 'AppColors.secondary'
        
        # Remove const before AppColors if present
        $content = $content -replace 'const AppColors\.', 'AppColors.'
        
        # Add import if not present
        if ($content -notmatch "import '../constants/app_colors.dart';") {
            $content = $content -replace "(import 'package:flutter/material.dart';)", "`$1`nimport '../constants/app_colors.dart';"
        }
        
        # Write back to file
        Set-Content $file $content -NoNewline
        
        Write-Host "Updated $file successfully"
    } else {
        Write-Host "File not found: $file"
    }
}

Write-Host "All remaining screens updated successfully"
