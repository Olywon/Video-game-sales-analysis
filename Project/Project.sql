DROP TABLE IF EXISTS sales, games, publishers, genres, platforms CASCADE;

CREATE TABLE platforms (
    platform_id SERIAL PRIMARY KEY,
    name        TEXT NOT NULL UNIQUE
);

CREATE TABLE genres (
    genre_id SERIAL PRIMARY KEY,
    name     TEXT NOT NULL UNIQUE
);

CREATE TABLE publishers (
    publisher_id SERIAL PRIMARY KEY,
    name         TEXT NOT NULL UNIQUE
);

CREATE TABLE games (
    game_id      INT PRIMARY KEY,
    name         TEXT NOT NULL,
    platform_id  INT NOT NULL REFERENCES platforms(platform_id),
    genre_id     INT REFERENCES genres(genre_id),
    publisher_id INT REFERENCES publishers(publisher_id),
    year         SMALLINT CHECK (year BETWEEN 1970 AND 2030),
    rank         INT
);

CREATE TABLE sales (
    game_id      INT PRIMARY KEY REFERENCES games(game_id) ON DELETE CASCADE,
    na_sales     NUMERIC(6,2) NOT NULL DEFAULT 0 CHECK (na_sales     >= 0),
    eu_sales     NUMERIC(6,2) NOT NULL DEFAULT 0 CHECK (eu_sales     >= 0),
    jp_sales     NUMERIC(6,2) NOT NULL DEFAULT 0 CHECK (jp_sales     >= 0),
    other_sales  NUMERIC(6,2) NOT NULL DEFAULT 0 CHECK (other_sales  >= 0),
    global_sales NUMERIC(6,2) NOT NULL DEFAULT 0 CHECK (global_sales >= 0)
);

CREATE INDEX idx_games_platform ON games(platform_id);
CREATE INDEX idx_games_genre    ON games(genre_id);
CREATE INDEX idx_games_year     ON games(year);

INSERT INTO platforms (name)
SELECT DISTINCT platform FROM staging_vgsales WHERE platform IS NOT NULL;

INSERT INTO genres (name)
SELECT DISTINCT genre FROM staging_vgsales WHERE genre IS NOT NULL;

INSERT INTO publishers (name)
SELECT DISTINCT publisher FROM staging_vgsales
WHERE publisher IS NOT NULL AND publisher <> 'N/A';

INSERT INTO games (game_id, name, platform_id, genre_id, publisher_id, year, rank)
SELECT s.stg_id, s.name, p.platform_id, ge.genre_id, pu.publisher_id,
       NULLIF(NULLIF(BTRIM(s.year), 'N/A'), '')::SMALLINT, s.rank
FROM staging_vgsales s
JOIN platforms  p  ON p.name  = s.platform
LEFT JOIN genres ge ON ge.name = s.genre
LEFT JOIN publishers pu ON pu.name = s.publisher;

INSERT INTO sales (game_id, na_sales, eu_sales, jp_sales, other_sales, global_sales)
SELECT stg_id, COALESCE(na_sales, 0), COALESCE(eu_sales, 0), COALESCE(jp_sales, 0),
       COALESCE(other_sales, 0), COALESCE(global_sales, 0)
FROM staging_vgsales;

SELECT g.name, p.name AS platform, s.global_sales
FROM games g
JOIN platforms p ON p.platform_id = g.platform_id
JOIN sales s     ON s.game_id     = g.game_id
ORDER BY s.global_sales DESC
LIMIT 10;

SELECT DISTINCT p.name
FROM platforms p
ORDER BY p.name;

SELECT g.name, p.name AS platform, g.year, s.na_sales
FROM games g
JOIN platforms p ON p.platform_id = g.platform_id
JOIN sales s     ON s.game_id     = g.game_id
WHERE g.year BETWEEN 2010 AND 2016
  AND s.na_sales > 5
ORDER BY s.na_sales DESC;

SELECT COUNT(*)                    AS total_games,
       ROUND(SUM(global_sales),1)  AS total_sales,
       ROUND(AVG(global_sales),2)  AS avg_sales,
       MIN(global_sales)           AS min_sales,
       MAX(global_sales)           AS max_sales
FROM sales;

SELECT ge.name AS genre,
       COUNT(*)                     AS games_count,
       ROUND(SUM(s.global_sales),1) AS total_sales,
       ROUND(AVG(s.global_sales),2) AS avg_sales
FROM games g
JOIN genres ge ON ge.genre_id = g.genre_id
JOIN sales s   ON s.game_id   = g.game_id
GROUP BY ge.name
ORDER BY total_sales DESC;

SELECT p.name AS platform,
       COUNT(*)                     AS games_count,
       ROUND(SUM(s.global_sales),1) AS total_sales
FROM games g
JOIN platforms p ON p.platform_id = g.platform_id
JOIN sales s     ON s.game_id     = g.game_id
GROUP BY p.name
HAVING COUNT(*) >= 100 AND SUM(s.global_sales) > 200
ORDER BY total_sales DESC;

SELECT pu.name AS publisher, COUNT(*) AS games_count
FROM games g
JOIN publishers pu ON pu.publisher_id = g.publisher_id
GROUP BY pu.name
ORDER BY games_count DESC
LIMIT 10;

SELECT g.name, s.global_sales,
       CASE WHEN s.global_sales >= 20 THEN 'Blockbuster'
            WHEN s.global_sales >= 10 THEN 'Hit'
            WHEN s.global_sales >= 1  THEN 'Solid'
            ELSE 'Niche' END AS category
FROM games g
JOIN sales s ON s.game_id = g.game_id
ORDER BY s.global_sales DESC
LIMIT 30;

SELECT ge.name AS genre,
       COUNT(*) AS total_games,
       SUM(CASE WHEN s.global_sales >= 10 THEN 1 ELSE 0 END) AS hits,
       ROUND(100.0 * SUM(CASE WHEN s.global_sales >= 10 THEN 1 ELSE 0 END) / COUNT(*), 1) AS hit_pct
FROM games g
JOIN genres ge ON ge.genre_id = g.genre_id
JOIN sales s   ON s.game_id   = g.game_id
GROUP BY ge.name
ORDER BY hit_pct DESC;

SELECT g.name, s.global_sales
FROM games g
JOIN sales s ON s.game_id = g.game_id
WHERE s.global_sales > (SELECT AVG(global_sales) FROM sales)
ORDER BY s.global_sales DESC
LIMIT 20;

SELECT DISTINCT pu.name AS publisher
FROM publishers pu
JOIN games g ON g.publisher_id = pu.publisher_id
WHERE g.platform_id IN (
    SELECT g2.platform_id
    FROM games g2
    JOIN sales s2 ON s2.game_id = g2.game_id
    GROUP BY g2.platform_id
    HAVING SUM(s2.global_sales) > 1000
)
ORDER BY pu.name;

SELECT p.name
FROM platforms p
WHERE EXISTS (
    SELECT 1
    FROM games g
    JOIN sales s ON s.game_id = g.game_id
    WHERE g.platform_id = p.platform_id
      AND s.global_sales > 20
)
ORDER BY p.name;

SELECT genre, ROUND(avg_sales, 2) AS avg_sales
FROM (
    SELECT ge.name AS genre, AVG(s.global_sales) AS avg_sales
    FROM games g
    JOIN genres ge ON ge.genre_id = g.genre_id
    JOIN sales s   ON s.game_id   = g.game_id
    GROUP BY ge.name
) t
WHERE avg_sales > (SELECT AVG(global_sales) FROM sales)
ORDER BY avg_sales DESC;

WITH ranked AS (
    SELECT ge.name AS genre, g.name AS game, s.global_sales,
           RANK() OVER (PARTITION BY ge.name ORDER BY s.global_sales DESC) AS rnk
    FROM games g
    JOIN genres ge ON ge.genre_id = g.genre_id
    JOIN sales s   ON s.game_id   = g.game_id
)
SELECT genre, rnk, game, global_sales
FROM ranked
WHERE rnk <= 3
ORDER BY genre, rnk;

SELECT g.name, s.global_sales,
       ROW_NUMBER() OVER (ORDER BY s.global_sales DESC) AS row_num,
       RANK()       OVER (ORDER BY s.global_sales DESC) AS rank,
       DENSE_RANK() OVER (ORDER BY s.global_sales DESC) AS dense_rank
FROM games g
JOIN sales s ON s.game_id = g.game_id
ORDER BY s.global_sales DESC
LIMIT 20;

WITH yearly AS (
    SELECT g.year, SUM(s.global_sales) AS total_sales
    FROM games g
    JOIN sales s ON s.game_id = g.game_id
    WHERE g.year IS NOT NULL
    GROUP BY g.year
)
SELECT year,
       ROUND(total_sales,1) AS total_sales,
       ROUND(LAG(total_sales) OVER (ORDER BY year),1) AS prev_year,
       ROUND(total_sales - LAG(total_sales) OVER (ORDER BY year),1) AS delta
FROM yearly
ORDER BY year;

WITH yearly AS (
    SELECT g.year, SUM(s.global_sales) AS total_sales
    FROM games g
    JOIN sales s ON s.game_id = g.game_id
    WHERE g.year IS NOT NULL
    GROUP BY g.year
)
SELECT year,
       ROUND(total_sales,1) AS total_sales,
       ROUND(SUM(total_sales) OVER (ORDER BY year),1) AS cumulative_sales
FROM yearly
ORDER BY year;

SELECT p.name AS platform, g.name AS game, s.global_sales,
       ROUND(100 * s.global_sales
             / SUM(s.global_sales) OVER (PARTITION BY p.platform_id), 2) AS pct_of_platform
FROM games g
JOIN platforms p ON p.platform_id = g.platform_id
JOIN sales s     ON s.game_id     = g.game_id
ORDER BY p.name, s.global_sales DESC;

SELECT g.name
FROM games g JOIN sales s ON s.game_id = g.game_id
WHERE s.na_sales > 20
UNION
SELECT g.name
FROM games g JOIN sales s ON s.game_id = g.game_id
WHERE s.eu_sales > 20;

SELECT p.name
FROM platforms p JOIN games g ON g.platform_id = p.platform_id
JOIN sales s ON s.game_id = g.game_id
GROUP BY p.name
HAVING SUM(s.na_sales) > 100
INTERSECT
SELECT p.name
FROM platforms p JOIN games g ON g.platform_id = p.platform_id
JOIN sales s ON s.game_id = g.game_id
GROUP BY p.name
HAVING SUM(s.jp_sales) > 100;

SELECT p.name
FROM platforms p JOIN games g ON g.platform_id = p.platform_id
JOIN sales s ON s.game_id = g.game_id
GROUP BY p.name
HAVING SUM(s.na_sales) > 100
EXCEPT
SELECT p.name
FROM platforms p JOIN games g ON g.platform_id = p.platform_id
JOIN sales s ON s.game_id = g.game_id
GROUP BY p.name
HAVING SUM(s.jp_sales) > 50;

SELECT ge.name AS genre,
       ROUND(SUM(s.na_sales),1)    AS na,
       ROUND(SUM(s.eu_sales),1)    AS eu,
       ROUND(SUM(s.jp_sales),1)    AS jp,
       ROUND(SUM(s.other_sales),1) AS other,
       ROUND(100 * SUM(s.na_sales) / SUM(s.global_sales), 1) AS na_pct,
       ROUND(100 * SUM(s.eu_sales) / SUM(s.global_sales), 1) AS eu_pct,
       ROUND(100 * SUM(s.jp_sales) / SUM(s.global_sales), 1) AS jp_pct
FROM games g
JOIN genres ge ON ge.genre_id = g.genre_id
JOIN sales s   ON s.game_id   = g.game_id
GROUP BY ge.name
ORDER BY jp_pct DESC;

BEGIN;

INSERT INTO games (game_id, name, platform_id, genre_id, publisher_id, year, rank)
VALUES (99999, 'Test Game: PostgreSQL Edition',
        (SELECT platform_id  FROM platforms  WHERE name = 'PS4'),
        (SELECT genre_id     FROM genres     WHERE name = 'Action'),
        (SELECT publisher_id FROM publishers WHERE name = 'Sony Computer Entertainment'),
        2024, 99999);

INSERT INTO sales (game_id, na_sales, eu_sales, jp_sales, other_sales, global_sales)
VALUES (99999, 1.00, 0.50, 0.20, 0.10, 1.80);

UPDATE sales
SET global_sales = na_sales + eu_sales + jp_sales + other_sales
WHERE game_id = 99999;

SELECT * FROM sales WHERE game_id = 99999;

DELETE FROM games WHERE game_id = 99999;
SELECT COUNT(*) FROM sales WHERE game_id = 99999;

ROLLBACK;