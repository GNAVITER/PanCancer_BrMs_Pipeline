#!/usr/bin/env python3
"""
辅助脚本：帮助查找参考文献库中缺少作者信息的条目
使用方法：python3 find_authors.py
"""

import re
import urllib.request
import json
from urllib.parse import quote

def extract_pmc_id(url):
    """从URL中提取PMC ID"""
    match = re.search(r'PMC(\d+)', url)
    return match.group(0) if match else None

def extract_doi(url):
    """从URL中提取DOI"""
    # 从各种URL格式中提取DOI
    patterns = [
        r'doi\.org/([^\s]+)',
        r'doi=([^\s&]+)',
        r'10\.\d+/[^\s]+',
    ]
    for pattern in patterns:
        match = re.search(pattern, url)
        if match:
            return match.group(1) if 'doi' in pattern else match.group(0)
    return None

def get_pubmed_info(pmc_id):
    """通过PMC ID获取PubMed信息"""
    try:
        # 使用PubMed API
        pmc_num = pmc_id.replace('PMC', '')
        url = f'https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi?db=pmc&id={pmc_num}&retmode=json'
        with urllib.request.urlopen(url, timeout=5) as response:
            data = json.loads(response.read())
            if 'result' in data and pmc_num in data['result']:
                return data['result'][pmc_num]
    except Exception as e:
        print(f"Error fetching {pmc_id}: {e}")
    return None

def parse_bib_file(filename):
    """解析BibTeX文件，找出缺少作者信息的条目"""
    with open(filename, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # 找出所有@article条目
    articles = re.findall(r'@article\{([^}]+)\}', content, re.DOTALL)
    
    missing_authors = []
    for article in articles:
        # 检查是否有author字段
        if 'author' not in article.lower():
            # 提取标题和URL
            title_match = re.search(r'title\s*=\s*\{([^}]+)\}', article)
            url_match = re.search(r'url\s*=\s*\{([^}]+)\}', article)
            journal_match = re.search(r'journal\s*=\s*\{([^}]+)\}', article)
            year_match = re.search(r'year\s*=\s*\{([^}]+)\}', article)
            
            if title_match:
                title = title_match.group(1)
                url = url_match.group(1) if url_match else ''
                journal = journal_match.group(1) if journal_match else ''
                year = year_match.group(1) if year_match else ''
                
                pmc_id = extract_pmc_id(url) if url else None
                doi = extract_doi(url) if url else None
                
                missing_authors.append({
                    'title': title,
                    'url': url,
                    'journal': journal,
                    'year': year,
                    'pmc_id': pmc_id,
                    'doi': doi
                })
    
    return missing_authors

if __name__ == '__main__':
    missing = parse_bib_file('references.bib')
    
    print(f"找到 {len(missing)} 个缺少作者信息的条目：\n")
    
    for i, entry in enumerate(missing, 1):
        print(f"{i}. {entry['title'][:80]}...")
        print(f"   期刊: {entry['journal']}")
        print(f"   年份: {entry['year']}")
        if entry['pmc_id']:
            print(f"   PMC ID: {entry['pmc_id']}")
            print(f"   PubMed链接: https://pubmed.ncbi.nlm.nih.gov/?term={entry['pmc_id']}")
        if entry['doi']:
            print(f"   DOI: {entry['doi']}")
            print(f"   DOI链接: https://doi.org/{entry['doi']}")
        print(f"   原始URL: {entry['url']}")
        print()



