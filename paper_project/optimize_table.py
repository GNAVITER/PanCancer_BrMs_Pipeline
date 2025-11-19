#!/usr/bin/env python3
"""Optimize table column widths in LaTeX file - ONLY for 表 1：核心分析工具与版本"""
import sys

tex_file = sys.argv[1] if len(sys.argv) > 1 else '99_build/manuscript.tex'

with open(tex_file, 'r', encoding='utf-8') as f:
    lines = f.readlines()

# Find table 1 and replace column widths
# Optimized widths: 步骤(10%), 工具/包(20%), 版本(10%), 来源/说明(15%), 备注(45%)
widths = ['0.10', '0.20', '0.10', '0.15', '0.45']

found_table = False
col_count = 0
table1_marker = '表 1：核心分析工具与版本'

for i, line in enumerate(lines):
    # Only process 表 1：核心分析工具与版本, ignore all other tables
    if table1_marker in line:
        found_table = True
        col_count = 0
    elif found_table:
        # Check if we've moved to another table (safety check)
        if '表 ' in line and table1_marker not in line:
            # We've moved past table 1, stop processing
            found_table = False
            break
        # Only process column width lines for table 1
        elif '>{\\raggedright\\arraybackslash}p{(\\linewidth -' in line and '\\real{' in line:
            # Replace the width value
            if col_count < len(widths):
                # Find and replace the width value (e.g., 0.2000 -> 0.10)
                # Need to preserve the backslash properly
                import re
                # Match: \real{0.XXXX} and replace with \real{new_width}
                pattern = r'\\real\{0\.\d+\}'
                # Use raw string with proper escaping for replacement
                replacement = r'\\real{' + widths[col_count] + r'}'
                line = re.sub(pattern, replacement, line, count=1)
                lines[i] = line
                col_count += 1
                if col_count == len(widths):
                    # Finished processing table 1, stop
                    found_table = False
                    print(f"Optimized table column widths for '{table1_marker}' in {tex_file}: {widths}")
                    break

with open(tex_file, 'w', encoding='utf-8') as f:
    f.writelines(lines)

