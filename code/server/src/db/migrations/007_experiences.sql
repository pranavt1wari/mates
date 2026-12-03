ALTER TABLE room_messages ADD COLUMN client_id TEXT;
ALTER TABLE messages ADD COLUMN client_id TEXT;
CREATE UNIQUE INDEX room_message_retry ON room_messages(community_id,sender_id,client_id);
CREATE UNIQUE INDEX message_retry ON messages(match_id,sender_id,client_id);
CREATE INDEX room_message_page ON room_messages(community_id,sent_at DESC,id DESC);
CREATE INDEX message_page ON messages(match_id,sent_at DESC,id DESC);
ALTER TABLE users ADD COLUMN discovery_paused BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE users ADD COLUMN profile_details JSONB NOT NULL DEFAULT '{}'::jsonb;
CREATE TABLE shared_recommendations (
 id UUID PRIMARY KEY, match_id UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
 added_by UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 domain TEXT NOT NULL CHECK(domain IN ('music','movie','book')),
 title TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE recommendation_responses (
 recommendation_id UUID REFERENCES shared_recommendations(id) ON DELETE CASCADE,
 user_id UUID REFERENCES users(id) ON DELETE CASCADE,
 tried BOOLEAN NOT NULL DEFAULT FALSE, reflection TEXT NOT NULL DEFAULT '',
 PRIMARY KEY(recommendation_id,user_id)
);
CREATE TABLE community_events (
 id UUID PRIMARY KEY, community_id UUID NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
 host_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
 starts_at TIMESTAMPTZ NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE event_attendees (
 event_id UUID REFERENCES community_events(id) ON DELETE CASCADE,
 user_id UUID REFERENCES users(id) ON DELETE CASCADE, PRIMARY KEY(event_id,user_id)
);
CREATE TABLE drop_comments (
 id UUID PRIMARY KEY, drop_id UUID NOT NULL REFERENCES drops(id) ON DELETE CASCADE,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 content TEXT NOT NULL, spoiler BOOLEAN NOT NULL DEFAULT FALSE, created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
ALTER TABLE users ADD COLUMN session_version INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE;
