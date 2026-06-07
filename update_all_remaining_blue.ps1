# PowerShell script to replace ALL remaining blue colors in the entire lib/screens directory

$files = Get-ChildItem -Path "lib/screens" -Filter "*.dart" -File

foreach ($file in $files) {
    Write-Host "Processing $($file.Name)..."
    
    # Read file content
    $content = Get-Content $file.FullName -Raw
    
    # Check if file has any blue colors
    if ($content -match 'Colors\.blue|0xFF3B82F6|0xFF2196F3|0xFF2563EB|0xFF7C3AED|0xFF1E3A8A') {
        Write-Host "  Found blue colors in $($file.Name), updating..."
        
        # Replace blue color codes with AppColors.secondary
        $content = $content -replace 'Color\(0xFF3B82F6\)', 'AppColors.secondary'
        $content = $content -replace 'Color\(0xFF2563EB\)', 'AppColors.secondaryDark'
        $content = $content -replace 'Color\(0xFF2196F3\)', 'AppColors.secondary'
        $content = $content -replace 'Color\(0xFF7C3AED\)', 'AppColors.secondaryDark'
        $content = $content -replace 'Color\(0xFF1E3A8A\)', 'AppColors.secondaryDark'
        
        # Replace Colors.blue references
        $content = $content -replace 'Colors\.blue\.shade50', 'AppColors.secondary.withOpacity(0.1)'
        $content = $content -replace 'Colors\.blue\.shade800', 'AppColors.secondary'
        $content = $content -replace 'Colors\.blue\.shade900', 'AppColors.secondaryDark'
        $content = $content -replace 'Colors\.blue\[50\]!?', 'AppColors.secondary.withOpacity(0.1)'
        $content = $content -replace 'Colors\.blue\[100\]!?', 'AppColors.secondary.withOpacity(0.2)'
        $content = $content -replace 'Colors\.blue\[200\]!?', 'AppColors.secondary.withOpacity(0.3)'
        $content = $content -replace 'Colors\.blue\[300\]!?', 'AppColors.secondary.withOpacity(0.5)'
        $content = $content -replace 'Colors\.blue\[400\]!?', 'AppColors.secondary.withOpacity(0.7)'
        $content = $content -replace 'Colors\.blue\[700\]!?', 'AppColors.secondary'
        $content = $content -replace 'Colors\.blue(?!\[|\.)', 'AppColors.secondary'
        
        # Remove const before AppColors if present
        $content = $content -replace 'const AppColors\.', 'AppColors.'
        
        # Add import if not present
        if ($content -notmatch "import '../constants/app_colors.dart';") {
            $content = $content -replace "(import 'package:flutter/material.dart';)", "`$1`nimport '../constants/app_colors.dart';"
        }
        
        # Write back to file
        Set-Content $file.FullName $content -NoNewline
        
        Write-Host "  Updated $($file.Name) successfully"
    }
}

Write-Host "`nAll files processed!"
