# Video Game Market Analysis Using PostgreSQL
Анализ мирового рынка видеоигр 1980–2020 на PostgreSQL.

## Данные
- **Датасет:** Video Game Sales (`vgsales.csv`)
- **Источник:** [Kaggle](https://www.kaggle.com/datasets/gregorut/videogamesales)
- **Объём:** 16 598 игр, 11 столбцов.

## Структура БД
- `games` — центральная таблица (название, год, внешние ключи).
- `sales` — 1:1 к `games` (продажи по регионам: NA, EU, JP, Other).
- `platforms`, `genres`, `publishers` — справочники.

## Как запустить
1. Создайте базу: `createdb vgsales` (или через DBeaver).
2. Скачайте `vgsales.csv` и положите в `data/`.
3. Выполните скрипты по очереди:
   - `sql/01_schema.sql`
   - `sql/02_load_data.sql`
   - `sql/03_queries.sql`
   - `sql/04_dml.sql`

## Основные концепты SQL
- **JOIN:** Связывание игр с продажами и справочниками.
- **GROUP BY / HAVING:** Агрегация продаж по жанрам и платформам.
- **CASE:** Категоризация игр (Blockbuster, Hit, Solid).
- **Подзапросы:** Скалярные, IN, EXISTS, Derived tables.
- **Window Functions:** `RANK() OVER (PARTITION BY ...)`, `LAG()`, `SUM() OVER`.
- **Set Operations:** `UNION`, `INTERSECT`, `EXCEPT`.

## Выводы
- Самая продаваемая игра — *Wii Sports* (82.74 млн).
- Япония сильно отличается по предпочтениям (RPG популярнее, чем Shooter).
- Пик рынка — 2008–2009 годы.