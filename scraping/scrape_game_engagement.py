from bs4 import BeautifulSoup
from pathlib import Path
import json
from datetime import datetime, timezone

def extract_2025_post_hrefs(html_file_path):
    with open(html_file_path, 'r', encoding='utf-8') as f:
        html_content = f.read()
    
    soup = BeautifulSoup(html_content, 'html.parser')
    
    post_title_elements = soup.find_all('a', {'data-testid': 'post-title-text'})
    
    hrefs_2025 = []
    
    for post_title in post_title_elements:
        post_unit = post_title.find_parent('div', {'data-testid': 'search-post-unit'})
        if not post_unit:
            continue
        
        time_element = post_unit.find('time', {'datetime': True})
        if not time_element:
            continue
        
        datetime_str = time_element.get('datetime', '')
        if not datetime_str:
            continue
        
        try:
            dt = datetime.fromisoformat(datetime_str.replace('Z', '+00:00'))
            start_date = datetime(2025, 3, 27, tzinfo=timezone.utc)
            end_date = datetime(2025, 9, 28, 23, 59, 59, tzinfo=timezone.utc)
            
            if not (start_date <= dt <= end_date):
                continue
        except (ValueError, AttributeError):
            continue
        
        href = post_title.get('href', '')
        if href:
            hrefs_2025.append(href)
    
    return hrefs_2025

if __name__ == '__main__':
    html_file = Path(__file__).parent.parent / 'data' / 'search_results' / 'marlins.html'
    hrefs = extract_2025_post_hrefs(html_file)
    
    name = html_file.stem
    output_dir = Path(__file__).parent.parent / 'data' / 'posts'
    output_dir.mkdir(parents=True, exist_ok=True)
    output_file = output_dir / f'{name}.json'
    
    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(hrefs, f, indent=2, ensure_ascii=False)
    
    print(f"Wrote {len(hrefs)} hrefs to {output_file}")

