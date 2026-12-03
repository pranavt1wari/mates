CREATE TABLE taste_story_settings (
 user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 vibe TEXT NOT NULL DEFAULT 'auto'
);
CREATE TABLE taste_capsules (
 id UUID PRIMARY KEY,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 snapshot JSONB NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX taste_capsules_owner ON taste_capsules(user_id,created_at DESC);
CREATE TABLE plot_twist_rounds (
 id UUID PRIMARY KEY,
 match_id UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
 round_number INTEGER NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 UNIQUE(match_id,round_number)
);
CREATE TABLE plot_twist_answers (
 round_id UUID REFERENCES plot_twist_rounds(id) ON DELETE CASCADE,
 user_id UUID REFERENCES users(id) ON DELETE CASCADE,
 answers JSONB NOT NULL,
 PRIMARY KEY(round_id,user_id)
);
