USE default;

-- Kafka-engine таблица
CREATE TABLE tg_messages_queue (
    message_id String,
    chat_id String,
    chat_title String,
    sender_id String,
    username String,
    first_name String,
    text String,
    date String,
	is_private UInt8,
	is_group UInt8,
    is_channel UInt8
) ENGINE = Kafka()
SETTINGS
    kafka_broker_list = 'kafka:9094',
    kafka_topic_list = 'tg_messages',
    kafka_group_name = 'clickhouse_consumer_group_v1',
    kafka_format = 'JSONEachRow',
    kafka_skip_broken_messages = 1000;

-- если хотим сразу проверить как читает
-- select * from tg_messages_queue settings stream_like_engine_allow_direct_select = 1;

-- обычная MergeTree-таблица
-- партицируем по месяцу года, чтобы потом эффективнее читать
CREATE TABLE tg_messages_raw (
    event_time DateTime,
    chat_id Int64,
    message_id Int64,
    chat_title String,
    sender_id String,
    username String,
    first_name String,
    text String,
	is_private UInt8,
	is_group UInt8,
    is_channel UInt8
) ENGINE = MergeTree()
PARTITION BY toYYYYMM(event_time)
ORDER BY (event_time, chat_id, message_id);

-- MV (триггер по сути) для загрузки из Kafka в MT-таблицу
CREATE MATERIALIZED VIEW tg_messages_mv TO tg_messages_raw AS
SELECT
    parseDateTimeBestEffort(date) AS event_time, -- CH сам подберет формат
    toInt64(chat_id) AS chat_id,
    toInt64(message_id) AS message_id,
    chat_title,
    sender_id,
    username,
    first_name,
    text,
    is_private,
    is_group,
    is_channel
FROM tg_messages_queue;

-- ReplacingMergeTree для дедупликации
-- все сообщения, что вставляются позже - будут перетирать предыдушую
-- строки с таким же ключем
-- партицируем по месяцу года, чтобы потом эффективнее читать и схлапывать
CREATE TABLE tg_messages(
    event_time DateTime,
    chat_id Int64,
    message_id String,
    chat_title String,
    sender_id String,
    username String,
    first_name String,
    text String,
    is_private UInt8,
    is_group UInt8,
    is_channel UInt8
)
ENGINE = ReplacingMergeTree()
PARTITION BY toYYYYMM(event_time)
ORDER BY (event_time, chat_id, message_id);

-- MV для загрузки из Kafka в ReplacingMT-таблицу
CREATE MATERIALIZED VIEW tg_messages_replacing_mv TO tg_messages AS
SELECT
    parseDateTimeBestEffort(date) AS event_time,
    message_id,
    toInt64(chat_id) AS chat_id,
    chat_title,
    sender_id,
    username,
    first_name,
    text,
    is_private,
    is_group,
    is_channel
FROM tg_messages_queue;
