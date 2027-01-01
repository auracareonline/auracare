-- AuraCircles are shared by all members (13+) instead of being split into
-- adult-only and teen-only spaces.
--
-- Existing teen-only seeded circles are merged into their shared counterparts
-- so their posts, memberships and moderator assignments are preserved. Circles
-- without a matching shared target are left untouched and simply become shared
-- once the audience column is dropped.

-- Move posts from the teen-only circles into the matching shared circle.
WITH pairs(src_slug, target_slug) AS (
  VALUES
    ('teen-academic-pressure', 'academic-pressure'),
    ('teen-everyday', 'everyday-challenges'),
    ('teen-friendships', 'friendships')
)
UPDATE "Post" p
SET "communityId" = t.id
FROM pairs pr
JOIN "Community" s ON s.slug = pr.src_slug
JOIN "Community" t ON t.slug = pr.target_slug
WHERE p."communityId" = s.id;

-- Preserve memberships without duplicating someone already in the target.
WITH pairs(src_slug, target_slug) AS (
  VALUES
    ('teen-academic-pressure', 'academic-pressure'),
    ('teen-everyday', 'everyday-challenges'),
    ('teen-friendships', 'friendships')
)
INSERT INTO "CommunityMembership" ("id", "communityId", "userId", "joinedAt")
SELECT gen_random_uuid(), t.id, m."userId", m."joinedAt"
FROM pairs pr
JOIN "Community" s ON s.slug = pr.src_slug
JOIN "Community" t ON t.slug = pr.target_slug
JOIN "CommunityMembership" m ON m."communityId" = s.id
ON CONFLICT ("communityId", "userId") DO NOTHING;

-- Preserve moderator assignments.
WITH pairs(src_slug, target_slug) AS (
  VALUES
    ('teen-academic-pressure', 'academic-pressure'),
    ('teen-everyday', 'everyday-challenges'),
    ('teen-friendships', 'friendships')
)
INSERT INTO "CommunityModerator" ("id", "communityId", "userId", "assignedAt")
SELECT gen_random_uuid(), t.id, m."userId", m."assignedAt"
FROM pairs pr
JOIN "Community" s ON s.slug = pr.src_slug
JOIN "Community" t ON t.slug = pr.target_slug
JOIN "CommunityModerator" m ON m."communityId" = s.id
ON CONFLICT ("communityId", "userId") DO NOTHING;

-- Remove the now-empty teen-only circles where a shared target exists.
WITH pairs(src_slug, target_slug) AS (
  VALUES
    ('teen-academic-pressure', 'academic-pressure'),
    ('teen-everyday', 'everyday-challenges'),
    ('teen-friendships', 'friendships')
)
DELETE FROM "Community" c
USING pairs pr
JOIN "Community" t ON t.slug = pr.target_slug
WHERE c.slug = pr.src_slug;

-- Communities no longer carry an audience restriction.
ALTER TABLE "Community" DROP COLUMN IF EXISTS "ageBands";
