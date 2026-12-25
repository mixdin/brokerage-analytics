# Сравнение трёх инвестиционных сервисов

[К проекту](../README.md) · [ER-диаграмма](ER.svg) · [Схема PostgreSQL](../database/01_schema.sql)

## Методика

Единица сравнения — действие инвестора. Для каждого из 11 сценариев я зафиксировал, что пользователь видит на экране или может узнать из инструкции, а затем определил, какие данные понадобятся для этого действия в модели четвёртого брокера.

Каждая ссылка ведёт к материалу, использованному при сравнении. **Э** — скриншот в RuStore, **И** — инструкция, **С** — описание сервиса или учебный материал. Прочерк означает, что подтверждения в изученных материалах не нашлось. Интерфейсы разных версий и каналов могут отличаться. Закрытые экраны под личной учётной записью не проверялись.

| Сценарий | Т-Инвестиции | Альфа-Инвестиции | СберИнвестиции | Таблицы модели |
|---|---|---|---|---|
| Портфель | [Э Сумма и быстрые действия](https://www.rustore.ru/catalog/app/ru.tinkoff.investing) | [Э Поиск и карточки выше баланса](https://www.rustore.ru/catalog/app/ru.alfadirect.app) | [Э Активы, движения, отрасли и счета](https://www.rustore.ru/catalog/app/ru.sberbank.investor) | `accounts`, `trades`, `quotes` |
| Результат | [И На главной открытые позиции](https://www.tbank.ru/invest/help/educate/yield-analysis/about/profit-check/) | [И Разница с налоговым результатом](https://alfabank.ru/make-money/investments/help/faq/nalogi/) | [Э Сравнение с индексом](https://www.rustore.ru/catalog/app/ru.sberbank.investor) | `cash_operations`, `trades`, `payouts` |
| Личность | [И Документы для квалификации](https://www.tbank.ru/invest/help/educate/qualification/about/terms/) | [С Для открытия нужен паспорт](https://alfabank.ru/make-money/investments/anketa/) | — | `clients`, `cities`, `tax_residencies` |
| Счета и ИИС | [И Отчёты по счёту и ИИС](https://www.tbank.ru/invest/help/educate/broker-report/about/get-report/) | [И Управление счетами](https://alfabank.ru/make-money/investments/help/faq/webview/) | [И Номер и дата договора ИИС](https://www.sberbank.ru/ru/person/investments/iis) | `accounts`, `account_types` |
| Тариф и счёт | [И Общий тариф для обычного счёта и ИИС](https://www.tbank.ru/invest/help/brokerage/account/get-bs/tariff/) | [И Смена тарифного плана](https://alfabank.ru/make-money/investments/help/faq/tarify/) | [И Настройки счёта в СберБанк Онлайн](https://www.sberbank.ru/ru/person/investments/broker_service/faq/7102?question=21224) | `tariffs`, `account_tariffs` |
| Рынок | [Э Карта акций](https://www.rustore.ru/catalog/app/ru.tinkoff.investing) | [Э Поиск по тикеру или ISIN](https://www.rustore.ru/catalog/app/ru.alfadirect.app) | [Э Цена, график и периоды](https://www.rustore.ru/catalog/app/ru.sberbank.investor) | `instruments`, `listings`, `quotes` |
| Покупка и отмена | [И Покупка, продажа, частичное исполнение](https://www.tbank.ru/invest/help/brokerage/account/trade-on-bs/buy-n-sell/) | [И Lite, Pro и история заявки](https://alfabank.ru/alfa-investor/education/lesson/t/42/) | [И Отмена остатка заявки](https://www.sberbank.ru/ru/person/investments/broker_service/faq/6942) | `orders`, `order_statuses`, `order_events`, `trades` |
| Ввод и вывод | [Э Быстрое пополнение](https://www.rustore.ru/catalog/app/ru.tinkoff.investing) | [И Пополнение из портфеля](https://alfabank.ru/make-money/investments/help/faq/webview/) | [И Вывод и свободный остаток](https://www.sberbank.ru/ru/person/investments/broker_service/faq/6942) | `cash_operations` |
| Дивиденды и купоны | [И Получение дивидендов](https://www.tbank.ru/invest/help/educate/how-it-works/ways-to-invest/dividend-yield/) | [И Выплаты и события эмитента](https://alfabank.ru/make-money/investments/help/faq/dividendy-i-kupony/) | [И Уведомления о выплатах](https://www.sberbank.ru/retail/ru/person/investments/broker_service/faq/7462) | `income_types`, `income_events`, `payouts` |
| Налоговый расчёт | [И Годовой отчёт и удержания](https://www.tbank.ru/invest/help/educate/broker-report/about/tax-report/) | [И Общий и детальный расчёты](https://alfabank.ru/make-money/investments/help/faq/nalogi/) | [И Справка по счёту за год на Android](https://www.sberbank.ru/ru/person/investments/tax) | `tax_categories`, `tax_lines`, `tax_operations` |
| Отчёты | [И Выбор счёта и даты](https://www.tbank.ru/invest/help/educate/broker-report/about/get-report/) | [И Заказ через профиль](https://alfabank.ru/make-money/investments/help/faq/otchetnost/) | [И Отчёты и выписки](https://www.sberbank.ru/ru/person/investments/tax) | `report_requests` |

## Как читать результаты

**Т-Инвестиции.** На главном экране сумма портфеля соседствует с быстрыми действиями. Это удобно для пополнения счёта. При этом результат по открытым позициям легко принять за итог по всем сделкам. В модели пополнение хранится отдельно от покупки, а оценку оставшихся бумаг можно восстановить по котировкам.

**Альфа-Инвестиции.** Поиск по тикеру или ISIN помогает найти бумагу. Доступные торговые действия зависят от режима интерфейса. В модели ISIN относится к бумаге, тикер и размер лота — к конкретной площадке. Лимит заявки и фактическая цена исполнения хранятся отдельно.

**СберИнвестиции.** Разделы портфеля позволяют менять разрез анализа. Процент на карте движения цен сам по себе не показывает вклад бумаги в рублях. Для такой оценки нужны количество, котировка и дата. В [функции формирования отчёта](../database/02_triggers.sql) остатки и последние доступные котировки определяются на конец периода.

## Что стало частью модели

- **Смена тарифа.** Чтобы воспроизвести комиссию прошлого месяца, нужны обе версии ставки и срок действия каждой на счёте. [Запрос по тарифам](../analysis/03_tariffs.sql) выбирает версию на момент сделки.
- **Налоговый перерасчёт.** Новый расчёт получает очередную версию в tax_lines. Реальные удержания и возвраты остаются отдельными строками tax_operations. Это позволяет отличить начисленный налог от движения денег.
- **Заказ документа.** В report_requests сохраняются счёт, период, тип документа и результат обработки. [Демонстрация](demo.sql) формирует брокерский отчёт и откатывает тестовую запись.

Ограничения учебной модели — один брокер, физические лица, рубли и один договор на счёт. Выбор таблиц, ключей и триггеров принадлежит проекту. По открытым материалам нельзя установить внутреннее устройство баз банков или оценить качество исполнения реальных сделок.
