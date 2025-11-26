import os
import json
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry
import re
import csv
import time
from pathlib import Path

def load_post_json():
    for file in os.listdir('data/posts'):
        if file.endswith('.json'):
            team_name = file.replace('.json', '')
            with open(os.path.join('data/posts', file), "r") as f:
                yield team_name, json.load(f)

def create_session():
    session = requests.Session()
    retry_strategy = Retry(
        total=3,
        backoff_factor=2,
        status_forcelist=[429, 500, 502, 503, 504],
        allowed_methods=["GET"]
    )
    adapter = HTTPAdapter(max_retries=retry_strategy)
    session.mount("https://", adapter)
    session.mount("http://", adapter)
    session.headers.update({'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'})
    return session

def get_post_json(post_url, session):
    url = f"https://www.reddit.com{post_url}.json"
    response = session.get(url)
    
    if response.status_code == 429:
        retry_after = response.headers.get('Retry-After')
        rate_limit_reset = response.headers.get('X-Ratelimit-Reset')
        if retry_after:
            wait_time = int(float(retry_after))
            print(f"  Rate limited. Waiting {wait_time} seconds (from Retry-After header)...")
            time.sleep(wait_time)
            response = session.get(url)
        elif rate_limit_reset:
            wait_time = int(float(rate_limit_reset))
            print(f"  Rate limited. Waiting {wait_time} seconds (from X-Ratelimit-Reset header)...")
            time.sleep(wait_time)
            response = session.get(url)
        else:
            raise requests.exceptions.HTTPError(f"429 Too Many Requests (no reset info)")
    
    rate_limit_remaining = response.headers.get('X-Ratelimit-Remaining')
    rate_limit_reset = response.headers.get('X-Ratelimit-Reset')
    
    if rate_limit_remaining:
        remaining = int(float(rate_limit_remaining))
        if remaining <= 5:
            if rate_limit_reset:
                wait_time = int(float(rate_limit_reset))
                print(f"  Only {remaining} requests remaining. Waiting {wait_time} seconds for reset...")
                time.sleep(wait_time)
            else:
                print(f"  Warning: Only {remaining} requests remaining (no reset time available)")
    
    response.raise_for_status()
    return response.json()

def extract_post_data(post_json):
    post_data = post_json[0]['data']['children'][0]['data']
    
    num_comments = post_data['num_comments']
    
    selftext = post_data['selftext']
    match = re.search(r'https://www\.mlb\.com/gameday/(\d+)/', selftext)
    game_pk = match.group(1) if match else None
    
    return {
        'num_comments': num_comments,
        'game_pk': game_pk
    }


if __name__ == '__main__':
    engagement_data = []
    session = create_session()
    
    for team_name, posts in load_post_json():
        total_posts = len(posts)
        print(f"Processing {team_name}: {total_posts} posts")
        for idx, post_url in enumerate(posts, 1):
            try:
                post_json = get_post_json(post_url, session)
                extracted = extract_post_data(post_json)
                
                if extracted['game_pk']:
                    engagement_data.append({
                        'game_pk': extracted['game_pk'],
                        'reddit_url': post_url,
                        'team_subreddit': team_name,
                        'number_comments': extracted['num_comments']
                    })
                
                if idx % 10 == 0 or idx == total_posts:
                    print(f"  Progress: {idx}/{total_posts}")
                
                time.sleep(2)
            except Exception as e:
                print(f"  [{idx}/{total_posts}] Error: {e}")
                continue
    
    output_file = Path(__file__).parent.parent / 'data' / 'engagement_data.csv'
    with open(output_file, 'w', newline='', encoding='utf-8') as f:
        writer = csv.DictWriter(f, fieldnames=['game_pk', 'reddit_url', 'team_subreddit', 'number_comments'])
        writer.writeheader()
        writer.writerows(engagement_data)
    
    print(f"Wrote {len(engagement_data)} records to {output_file}")