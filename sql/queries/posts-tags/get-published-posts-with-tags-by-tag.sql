SELECT
    p.id,
    p.title,
    p.meta_description,
    p.slug,
    p.content,
    p.status,
    p.views,
    p.published_at,
    p.created_at,
    p.updated_at,

    t.id AS "tag_id?",
    t.name AS "tag_name?",
    t.slug AS "tag_slug?",
    t.meta_description AS "tag_meta_description?",
    t.created_at AS "tag_created_at?",
    t.colour AS "tag_colour?",
    t.published AS "tag_published?"

FROM posts AS p

LEFT JOIN posts_tags AS pt ON pt.post_id = p.id
LEFT JOIN tags AS t ON t.id = pt.tag_id

WHERE p.status = $2
    AND EXISTS (
        SELECT 1
        FROM posts_tags AS filter_pt
        INNER JOIN tags AS filter_t ON filter_t.id = filter_pt.tag_id
        WHERE filter_pt.post_id = p.id
            AND filter_t.slug = $1
    )

ORDER BY p.published_at DESC NULLS LAST, p.created_at DESC;
