CREATE OR REPLACE VIEW tg_messages_sentiment_v AS
select
    t.event_time,
    t.chat_id,
    t.message_id,
    t.chat_title,
    t.sender_id,
    t.username,
    t.first_name,
	t.text,
    detectTonality(t.text) AS sentiment_score,
    CASE
        WHEN detectTonality(t.text) > 0.1 THEN 'позитивно'
        WHEN detectTonality(t.text) < -0.05 THEN 'негативно'
        ELSE 'нейтрально'
    END AS sentiment_label
from tg_messages t
where text != '';
