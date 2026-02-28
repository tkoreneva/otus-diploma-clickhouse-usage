-- кол-ва сообщений по каналам
select username, count(1)
from tg_messages_raw group by username
order by 2 desc;

-- легковесный-delete для минорных "ораторов"
DELETE FROM tg_messages
WHERE username IN (
	select username from (
		select username, count(1) as cnt
		from tg_messages
		group by username
		having cnt < 100
	)
);
DELETE FROM tg_messages
WHERE first_name IN (
	select first_name from (
		select first_name , count(1) as cnt
		from tg_messages
		group by first_name
		having cnt < 100
	)
);

-- проверка дубликатов
select chat_id, message_id, count(1)
from tg_messages_raw
group by chat_id, message_id
having count(1) > 1;

-- проверка кол-ва и размера таблиц
SELECT
    table,
    formatReadableSize(sum(bytes)) AS size,
    sum(rows) AS rows,
    sum(bytes) AS bytes_raw
FROM system.parts
WHERE active AND database = 'default'
GROUP BY table
ORDER BY bytes_raw DESC;

-- принудительный запуск мержа для ReplacingMT-таблицы
optimize table tg_messages final;
