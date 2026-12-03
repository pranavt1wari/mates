.PHONY: help install dev server test typecheck app-test app-analyze docs docs-build clean

help:
	@printf '%s\n' 'MATES development commands:' '  make install      Install backend dependencies' '  make dev           Start the backend in watch mode' '  make server        Start the backend' '  make test          Run backend tests' '  make typecheck     Type-check backend' '  make app-test      Run Flutter tests' '  make app-analyze   Analyze Flutter app' '  make docs-build    Build documentation (requires MkDocs)' '  make clean         Remove generated app/backend artifacts'

install:
	cd code/server && npm ci

dev:
	cd code/server && npm run dev

server:
	cd code/server && npm start

test:
	cd code/server && npm test

typecheck:
	cd code/server && npm run typecheck

app-test:
	cd code/app && flutter test

app-analyze:
	cd code/app && flutter analyze

docs:
	python -m mkdocs serve

docs-build:
	python -m mkdocs build --strict

clean:
	cd code/app && flutter clean
	rm -rf code/server/.pgdata site
