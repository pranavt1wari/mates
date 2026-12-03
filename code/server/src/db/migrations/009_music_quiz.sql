CREATE TABLE music_quiz_runs (
 id UUID PRIMARY KEY,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 artist_id TEXT NOT NULL,
 artist_name TEXT NOT NULL,
 questions JSONB NOT NULL,
 answers JSONB NOT NULL DEFAULT '[]',
 deadline TIMESTAMPTZ NOT NULL,
 score INTEGER CHECK(score BETWEEN 0 AND 100),
 created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX music_quiz_owner ON music_quiz_runs(user_id,created_at DESC);
