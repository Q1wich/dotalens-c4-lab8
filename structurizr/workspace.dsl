workspace "DotaLens / ЛР №8" "Архітектура системи інтелектуального аналізу матчів Dota 2" {
    !impliedRelationships false
    model {
        player = person "Гравець" "Аналізує власні матчі й шукає, що покращити."
        analyst = person "Аналітик" "Вивчає матчі й тенденції для порівняння."
        game = softwareSystem "Dota 2" "Джерело файлів реплеїв завершених матчів." "External"
        openDota = softwareSystem "OpenDota" "Надає статистику завершених матчів за їхніми ідентифікаторами." "External"

        dota = softwareSystem "DotaLens" "Імпортує дані матчів, оцінює гру та формує знахідки й рекомендації." {
            web = container "Вебзастосунок" "Імпорт, вибір матчу й гравця, відображення результатів і тенденцій." "React, TypeScript" "Browser"
            api = container "DotaLens API" "Розбирає реплеї без постійного збереження файлів, керує імпортом, аналізом і переглядом результатів." "Python, FastAPI" {
                group "Представлення" {
                    routes = component "HTTP-маршрути" "Приймають запити й повертають результати." "FastAPI"
                    session = component "Контекст сесії" "Надає поточного користувача." "Python"
                }
                group "Застосунок" {
                    imports = component "Керування імпортом" "Імпортує або доповнює матч." "Python"
                    analysis = component "Керування аналізом" "Запускає аналіз і керує станом спроби." "Python"
                    situation = component "Підготовка й оцінювання ситуацій" "Перевіряє дані й викликає ScoringPort." "Python"
                    findings = component "Виявлення помилок і патернів" "Формує знахідки й рекомендації." "Python"
                    queries = component "Запити перегляду" "Шукає матчі та читає завершені результати." "Python"
                }
                group "Інфраструктура" {
                    replay = component "Читач реплеїв" "Перевіряє та розбирає реплей." "Python"
                    openAdapter = component "Адаптер OpenDota" "Нормалізує статистику. Реалізує MatchStatsPort." "Python, HTTP-клієнт"
                    scoring = component "Адаптер A3" "Реалізує ScoringPort. Викликає A3." "Python, HTTP-клієнт"
                    repos = component "Репозиторії MySQL" "Читають і записують дані через MySQL." "Python, драйвер MySQL"
                }
            }
            ml = container "Сервіс оцінювання A3" "Обчислює оцінки ігрових ситуацій заданою версією моделі. Не пише в базу." "Python, FastAPI"
            db = container "База даних DotaLens" "Матчі, учасники, події, спроби аналізу та результати за схемою ЛР №4." "MySQL" "Database"
        }

        player -> dota "Імпортує й аналізує матчі"
        analyst -> dota "Імпортує й аналізує матчі"
        player -> game "Запитує реплей у Dota 2"
        analyst -> game "Запитує реплей у Dota 2"
        dota -> openDota "Запитує статистику за ID матчу"

        player -> web "Вводить дані й переглядає результати" "HTTPS"
        analyst -> web "Вводить дані й переглядає результати" "HTTPS"
        webApi = web -> api "Запитує імпорт, аналіз або перегляд результатів" "HTTPS/REST" "LogicalWebApi"
        api -> openDota "Запитує статистику завершеного матчу" "HTTPS/JSON"
        apiMl = api -> ml "Передає дані для оцінювання та отримує оцінки" "HTTP/JSON (localhost у Production)"
        apiDb = api -> db "Читає та записує матчі, спроби й результати" "SQL (протокол MySQL, TCP)"

        web -> routes "Надсилає запити" "HTTPS/REST"
        routes -> session "Отримує поточного користувача"
        routes -> imports "Запускає імпорт"
        routes -> analysis "Запускає аналіз"
        routes -> queries "Запитує результати"
        imports -> replay "Зчитує реплей"
        imports -> openAdapter "Запитує статистику"
        imports -> repos "Зберігає матч"
        analysis -> repos "Керує спробою"
        analysis -> situation "Запитує оцінки"
        analysis -> findings "Виконує включений UC-03"
        situation -> scoring "Викликає ScoringPort"
        findings -> repos "Читає й записує результати"
        queries -> repos "Читає завершені результати"
        openAdapter -> openDota "Запитує статистику за ID матчу" "HTTPS/JSON"
        scoring -> ml "Передає дані й версію моделі, отримує оцінки" "HTTP/JSON"
        repos -> db "Виконує запити й транзакції" "SQL (протокол MySQL, TCP)"

        deploymentEnvironment "Production" {
            client = deploymentNode "Пристрій користувача" "Робочий комп'ютер користувача." "Клієнтська ОС" {
                browser = deploymentNode "Браузер" "Виконує клієнтський застосунок." "Веббраузер" {
                    webProd = containerInstance web
                }
            }
            appVm = deploymentNode "VM застосунку" "Приймає зовнішні HTTPS-запити та виконує серверні процеси." "Linux" {
                nginx = infrastructureNode "Nginx" "Роздає статичні файли React і пересилає /api до DotaLens API." "Nginx"
                runtime = deploymentNode "Середовище Python" "Окремі процеси API та A3; API викликає A3 через localhost." "Python, Uvicorn" {
                    apiProd = containerInstance api
                    mlProd = containerInstance ml
                }
            }
            dataVm = deploymentNode "VM даних" "Приватний вузол даних. Резервні копії зберігаються поза цією VM." "Linux" {
                mysqlRuntime = deploymentNode "MySQL у приватній мережі" "СУБД приймає запити лише від API в приватній мережі." "MySQL" {
                    dbProd = containerInstance db
                }
            }
            provider = deploymentNode "Інфраструктура OpenDota" "Зовнішнє середовище, поза керуванням DotaLens." "Керована зовнішнім постачальником" {
                openProd = softwareSystemInstance openDota
            }
            webProd -> nginx "Відкриває сайт і надсилає /api" "HTTPS"
            nginx -> apiProd "Проксує /api" "HTTP (localhost)"
        }
    }
    views {
        systemContext dota "Context" "Системний контекст DotaLens" {
            include player analyst game openDota dota
            autoLayout lr
            title "DotaLens — системний контекст"
            properties {
                "structurizr.metadata" "false"
            }
        }
        container dota "Containers" "Контейнери та протоколи DotaLens" {
            include player analyst web api ml db openDota
            autoLayout lr
            title "DotaLens — контейнери"
            properties {
                "structurizr.metadata" "false"
            }
        }
        component api "ApiComponents" "Представлення, логіка застосунку та інфраструктура DotaLens API" {
            include *
            title "DotaLens API — компоненти"
            properties {
                "structurizr.metadata" "false"
            }
        }
        dynamic dota "UC02" "Успішний аналіз матчу з придатною історією; кроки 7–8 виконуються в межах включеного UC-03." {
            player -> web "Обирає матч і гравця"
            webApi "Передає ID та слот"
            apiDb "Читає матч, учасника й події"
            apiDb "Записує спробу: running"
            apiMl "Запитує оцінки моделі"
            apiDb "Зберігає оцінки"
            apiDb "Читає історію гравця"
            apiDb "Записує результати UC-03"
            apiDb "Ставить completed"
            title "DotaLens — UC-02 «Проаналізувати матч»"
            properties {
                "structurizr.metadata" "false"
            }
        }
        deployment * "Production" "ProductionDeployment" "Заплановане робоче розгортання DotaLens" {
            include *
            exclude "webProd -> apiProd"

            title "DotaLens — розгортання Production"
            properties {
                "structurizr.metadata" "false"
            }
        }
        styles {
            element "Person" {
                shape Person
                background #17365d
                color #ffffff
            }
            element "Software System" {
                background #24578e
                color #ffffff
            }
            element "External" {
                background #56616d
                color #ffffff
            }
            element "Container" {
                background #397cb7
                color #ffffff
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Component" {
                width 340
                height 238
                fontSize 26
                background #d8eafa
                color #162b44
            }
            element "Infrastructure Node" {
                background #e7ecf2
                color #172d45
            }
            relationship "Relationship" {
                fontSize 24
                width 195
                color #47566a
            }
        }
    }
}

