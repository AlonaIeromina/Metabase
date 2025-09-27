--All tasks by status over time
SELECT
  DATE_TRUNC('day', cm.timestamp::timestamp) AS day,
  action->>'status' AS status,
  COUNT(*) AS task_count
FROM chat_messages cm
JOIN chat_sessions cs ON cm.session_id = cs.session_id
JOIN LATERAL jsonb_array_elements(cm.metadata->'complianceActions') AS action ON TRUE
WHERE cm.metadata->'complianceActions' IS NOT NULL
	and {{Jurisdiction}}
 	and {{Oversight_Function}}
GROUP BY day, status
ORDER BY day, status;



--Average Conversation Duration
WITH session_times AS (
  SELECT
    session_id,
    MIN(timestamp) AS session_start,
    MAX(timestamp) AS session_end
  FROM chat_messages
  GROUP BY session_id
)

SELECT
  DATE_TRUNC('day', session_start) AS date,
  AVG(EXTRACT(EPOCH FROM session_end - session_start)) / 60 AS avg_duration_minutes
FROM session_times
--WHERE {{user_id}}
GROUP BY date
ORDER BY date;

--Keywords
-- Flatten keywords
SELECT
  keyword,
  SUM(count) AS total_mentions
FROM (
  SELECT
    jsonb_object_keys(keywords::jsonb) AS keyword,
    (keywords::jsonb ->> jsonb_object_keys(keywords::jsonb))::int AS count
  FROM analytics.keyword_entity_mentions_enhanced
  
) AS flattened
GROUP BY keyword
ORDER BY total_mentions DESC
--LIMIT 20;

--Entities
-- Flatten entities
SELECT
  entity,
  SUM(count) AS total_mentions
FROM (
  SELECT
    jsonb_object_keys(entities::jsonb) AS entity,
    (entities::jsonb ->> jsonb_object_keys(entities::jsonb))::int AS count
  FROM analytics.keyword_entity_mentions_enhanced
  
) AS flattened
GROUP BY entity
ORDER BY total_mentions DESC
--LIMIT 20;

--Frequency of all references
-- metadata->'references' (structured objects)
-- metadata->'complianceActions'->'regulations' (array of strings)
SELECT
 -- source,
  reference,
  COUNT(*) AS frequency
FROM (
  SELECT 'reference_title' AS source, ref->>'title' AS reference
  FROM chat_messages, LATERAL jsonb_array_elements(metadata->'references') AS ref

  UNION ALL

  SELECT 'compliance_regulation', regulation
  FROM chat_messages,
  LATERAL jsonb_array_elements(metadata->'complianceActions') AS action,
  LATERAL jsonb_array_elements_text(action->'regulations') AS regulation
) AS combined
-- where {{user_id}}
GROUP BY source, reference
having COUNT(*) > 8
ORDER BY frequency DESC
--LIMIT 30;

--Task Distribution by Type
SELECT
  action->>'type' AS task_type,
  COUNT(*) AS count
FROM chat_messages,
LATERAL jsonb_array_elements(metadata->'complianceActions') AS action
where {{user_id}}
GROUP BY task_type
ORDER BY count DESC;

--Task Distribution by Priority
SELECT
  action->>'priority' AS task_priority,
  COUNT(*) AS count
FROM chat_messages,
LATERAL jsonb_array_elements(metadata->'complianceActions') AS action
where {{user_id}}
GROUP BY task_priority
ORDER BY count DESC;

--Average Messages per Conversation
SELECT
  DATE_TRUNC('day', timestamp) AS date,
  COUNT(*)::float / COUNT(DISTINCT session_id) AS avg_messages_per_conversation
FROM chat_messages
WHERE {{user_id}}
GROUP BY date
ORDER BY date;

--User Keyword Trends
SELECT
  keyword,
  COUNT(*) AS count,
  user_id,
  message_date
FROM analytics.user_keyword_entity_trends
WHERE 1=1
  [[AND {{user_id}}]]
  [[AND {{message_date}}]]
  AND keyword IS NOT NULL
GROUP BY keyword, user_id, message_date
ORDER BY count DESC

--User Entity Trends
--filter entity is no EMPTY
--summarize count
--by entity, user id
--sort count