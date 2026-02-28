-- отладка вычленения биграмм
with
['более','больше','далее','донатом','другом','задонатить','здесь','злому','известно','канале','каналу','которые','кроме',
'миллионов','может','можно','написать','новости','новость','образом','оставляйте','отдай','платим','поддержите','подписаться','подписывайся',
'подписывайтесь','подпишись','после','предложить','пресс','прислать','присылай','прошлому','прямой','редакции','рублей','словам','службе',
'сообщил','стало','таким','типичная','тысячи','читать','эксклюзив','этого','эторостов','эфир'] AS stop_words,
t_words as (
    select
        /*alphaTokens(lowerUTF8(text)) AS all_words -- удаляет кириллицу */
    	tokens(lowerUTF8(replaceRegexpAll(text, '[«»""''„“".,!?;:()\\d-]', ' '))) AS all_words
    from tg_messages final
    where text != ''
    	and event_time >= '2025-03-01 00:00:00' AND event_time < '2025-04-01 00:00:00'
),
t_filtered as (
    select
        arrayFilter(x -> lengthUTF8(x) >= 4 and match(x, '^[а-я]+$') and NOT has(stop_words, x), all_words) AS words
    from t_words
),
t_phrases_prepared AS (
    SELECT
        -- массив кортежей (исходная фраза, стеммированная фраза)
        arrayMap(
            i -> (
                concat(words[i], ' ', words[i + 1]),
                concat(stem('ru', words[i]), ' ', stem('ru', words[i + 1]))
            ),
            range(1, length(words))
        ) AS phrase_tuples
    FROM t_filtered
),
t_phrases AS (
    SELECT
        arrayJoin(phrase_tuples) AS phrases
    FROM t_phrases_prepared
)
SELECT
	phrases.2 AS phrase_stemmed,
	any(phrases.1) AS example_phrase,
	count() AS cnt
FROM t_phrases
GROUP BY phrase_stemmed
having cnt > 1000 --топ?
ORDER BY cnt DESC
LIMIT 200;


-- целевая AggrMT-table
CREATE TABLE tg_phrases_agg (
    event_date Date,
    phrase_stemmed String,
    example_phrase SimpleAggregateFunction(any, String),
    cnt AggregateFunction(count, UInt64)
)
ENGINE = AggregatingMergeTree()
ORDER BY (event_date, phrase_stemmed);

-- MV для загрузки новых данных по фразам
CREATE MATERIALIZED VIEW tg_phrases_mv TO tg_phrases_agg as
WITH
['более','больше','далее','донатом','другом','задонатить','здесь','злому','известно','канале','каналу','которые','кроме',
'миллионов','может','можно','написать','новости','новость','образом','оставляйте','отдай','платим','поддержите','подписаться','подписывайся',
'подписывайтесь','подпишись','после','предложить','пресс','прислать','присылай','прошлому','прямой','редакции','рублей','словам','службе',
'сообщил','стало','таким','типичная','тысячи','читать','эксклюзив','этого','эторостов','эфир'] AS stop_words,
t_words as (
    select
		toDate(event_time) as event_date,
    	tokens(lowerUTF8(replaceRegexpAll(text, '[«»""''„“".,!?;:()\\d-]', ' '))) AS all_words
    from tg_messages
    where text != ''
),
t_filtered as (
    select
    	event_date,
        arrayFilter(x -> lengthUTF8(x) >= 4 and match(x, '^[а-я]+$') and NOT has(stop_words, x), all_words) AS words
    from t_words
),
t_phrases_prepared AS (
    select
    	event_date,
        arrayMap(
            i -> (
                concat(words[i], ' ', words[i + 1]),
                concat(stem('ru', words[i]), ' ', stem('ru', words[i + 1]))
            ),
            range(1, length(words))
        ) AS phrase_tuples
    FROM t_filtered
),
t_phrases AS (
    select
    	event_date,
        arrayJoin(phrase_tuples) AS phrases
    FROM t_phrases_prepared
)
select
    event_date,
    phrases.2 AS phrase_stemmed,
    anySimpleState(phrases.1) AS example_phrase,
    countState() AS cnt
FROM t_phrases
GROUP BY event_date, phrase_stemmed;


-- колво
select count(1) from tg_phrases_agg;

-- контент
SELECT
    event_date,
    phrase_stemmed,
    example_phrase,
    countMerge(cnt) AS total_count -- ОБЯЗАТЕЛЬНО
FROM tg_phrases_agg
GROUP BY event_date, phrase_stemmed, example_phrase
order by total_count desc
LIMIT 100;


-- прогрузка исторических данных
INSERT INTO tg_phrases_agg
WITH
['более','больше','далее','донатом','другом','задонатить','здесь','злому','известно','канале','каналу','которые','кроме',
'миллионов','может','можно','написать','новости','новость','образом','оставляйте','отдай','платим','поддержите','подписаться','подписывайся',
'подписывайтесь','подпишись','после','предложить','пресс','прислать','присылай','прошлому','прямой','редакции','рублей','словам','службе',
'сообщил','стало','таким','типичная','тысячи','читать','эксклюзив','этого','эторостов','эфир'] AS stop_words,
t_words as (
    select
		toDate(event_time) as event_date,
    	tokens(lowerUTF8(replaceRegexpAll(text, '[«»""''„“".,!?;:()\\d-]', ' '))) AS all_words
    from tg_messages
    where text != ''
    and event_time >= '2026-02-01 00:00:00' AND event_time < '2026-03-01 00:00:00'
),
t_filtered as (
    select
    	event_date,
        arrayFilter(x -> lengthUTF8(x) >= 4 and match(x, '^[а-я]+$') and NOT has(stop_words, x), all_words) AS words
    from t_words
),
t_phrases_prepared AS (
    select
    	event_date,
        arrayMap(
            i -> (
                concat(words[i], ' ', words[i + 1]),
                concat(stem('ru', words[i]), ' ', stem('ru', words[i + 1]))
            ),
            range(1, length(words))
        ) AS phrase_tuples
    FROM t_filtered
),
t_phrases AS (
    select
    	event_date,
        arrayJoin(phrase_tuples) AS phrases
    FROM t_phrases_prepared
)
select
    event_date,
    phrases.2 AS phrase_stemmed,
    anySimpleState(phrases.1) AS example_phrase,
    countState() AS cnt
FROM t_phrases
where isValidUTF8(phrase_stemmed)
  AND lengthUTF8(phrase_stemmed) < 100
GROUP BY event_date, phrase_stemmed
HAVING count() > 10;


-- полнотекстовый поиск
-- индекс
ALTER TABLE tg_messages ADD INDEX phrases_idx text TYPE tokenbf_v1(4096, 2, 0) GRANULARITY 1;

-- пример запроса с поиском по токенам
select * from tg_messages
where text != ''
and event_time >= '2026-02-01 00:00:00' AND event_time < '2026-03-01 00:00:00'
and hasAllTokens(lowerUTF8(text), 'россии украины');
