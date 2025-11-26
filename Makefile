.PHONY: scrape extract

scrape:
	uv run python -m scraping.scrape_game_engagement

extract:
	uv run python -m scraping.extract_comment_data