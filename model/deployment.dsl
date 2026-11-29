# Wdrożenie - chmura w EOG (region podstawowy + zapasowy) oraz placówki. Bez technologii (punkt 3).
# Instancje w placówkach i na styku z placówkami mają krótkie opisy (description), żeby diagram 04b był czytelny; pełne opisy kontenerów i systemów są na L1/L2.

prod = deploymentEnvironment "Produkcja" {
    primaryGroup = deploymentGroup "Region podstawowy"

    primary = deploymentNode "Region podstawowy (EOG)" "Chmura publiczna na terenie EOG (NFR-NIE-01, NFR-ZGO-04)." {
        lb = infrastructureNode "Równoważenie obciążenia" "Rozdziela ruch między strefy, filtruje ataki."
        web = deploymentNode "Hosting aplikacji webowych" "Pliki portalu i paneli udostępniane przez sieć CDN; aplikacje działają w przeglądarce." {
            containerInstance soz.patientPortal primaryGroup
            containerInstance soz.doctorPanel primaryGroup
            containerInstance soz.adminPanel primaryGroup
        }
        vpnHub = infrastructureNode "Brama VPN" "Tunele VPN z placówek."

        az = deploymentNode "Strefy dostępności A, B" "Każda z 2 stref ma pełny zestaw usług, w tym 6 instancji API (1.4.7); awaria strefy nie przerywa pracy (NFR-NIE-01)." "" "" 2 {
            cluster = deploymentNode "Klaster kontenerów" "Autoskalowanie, wdrożenia bez przestojów (NFR-SKA-03, NFR-DOS-05)." {
                gwInst = containerInstance soz.apiGateway primaryGroup
                idInst = containerInstance soz.identity primaryGroup
                intInst = containerInstance soz.integration primaryGroup {
                    description "Wymiana danych z systemami zewnętrznymi."
                }
                queueInst = containerInstance soz.eventQueue primaryGroup
                services = deploymentNode "Usługi aplikacyjne" "Wizyty, Telekonsultacje, Dokumentacja, Zlecenia i wyniki, Rozliczenia, Powiadomienia." {
                    apptInst = containerInstance soz.appointments primaryGroup {
                        description "Grafiki, terminy i rezerwacje."
                    }
                    containerInstance soz.telehealth primaryGroup
                    containerInstance soz.records primaryGroup
                    containerInstance soz.orders primaryGroup
                    containerInstance soz.billing primaryGroup
                    containerInstance soz.notifications primaryGroup
                }
            }
        }

        dbNode = deploymentNode "Baza relacyjna" "1 węzeł główny i 2 repliki rozłożone na strefy A i B." {
            dbInst = containerInstance soz.database primaryGroup
        }
        blobNode = deploymentNode "Magazyn obiektów" "Warstwy gorąca i zimna; dane szyfrowane." {
            blobInst = containerInstance soz.blobStore primaryGroup
        }
        dwNode = deploymentNode "Magazyn analityczny" "Oddzielony od baz operacyjnych (NFR-WYD-06)." {
            containerInstance soz.warehouse primaryGroup
        }
        auditNode = deploymentNode "Magazyn audytu" "Tylko dopisywanie, blokada modyfikacji WORM (NFR-BEZ-08)." {
            auditInst = containerInstance soz.auditLog primaryGroup
        }
        monitoring = deploymentNode "Monitorowanie i logi" "Usługa zarządzana: metryki, alerty, logi bez danych pacjentów (NFR-MON-01..04)." {
            monInst = containerInstance soz.monitoring primaryGroup
        }
    }

    dr = deploymentNode "Region zapasowy (EOG)" "Przejmuje pracę po awarii regionu: RPO ≤ 5 min, RTO 1-4 h (NFR-NIE-02/03)." {
        standby = infrastructureNode "Klaster w gotowości" "Usługi uruchamiane przy przełączeniu regionu."
        drDb = infrastructureNode "Replika bazy relacyjnej" "Gotowa do przejęcia roli bazy głównej."
        drBlob = infrastructureNode "Replika magazynu obiektów" "Kopia obrazów i dokumentów."
        backups = infrastructureNode "Kopie zapasowe" "Codzienne, szyfrowane, niemodyfikowalne (NFR-NIE-04)."
    }

    # Placówki: 5 szpitali i 20 przychodni. Region chmury i laboratoria zewnętrzne są poza nimi (osobne węzły najwyższego poziomu).
    hospital = deploymentNode "Szpital" "Każdy z 5 szpitali sieci." "" "" 5 {
        # Węzeł infrastruktury nie ma krotności w Structurizr - liczba routerów w nazwie.
        vpn = infrastructureNode "Router VPN ×2" "Dwa łącza od różnych operatorów."
        edgeNode = infrastructureNode "Węzeł awaryjny" "Szyfrowana kopia planu dnia (NFR-DOS-06)."
        workstations = infrastructureNode "Stanowiska personelu" "Panele lekarza i administracji."
        # Systemy szpitalne (HIS, PACS i LIS szpitala) pozostają poza SOZ (FR-INT-01..03).
        hisInst = softwareSystemInstance his primaryGroup {
            description "HIS, PACS i LIS szpitala."
        }
    }

    clinic = deploymentNode "Przychodnia" "Każda z 20 przychodni sieci." "" "" 20 {
        vpn = infrastructureNode "Router VPN" "Tunel do chmury."
        edgeNode = infrastructureNode "Węzeł awaryjny" "Szyfrowana kopia planu dnia (NFR-DOS-06)."
        workstations = infrastructureNode "Stanowiska personelu" "Panele lekarza i administracji."
    }

    # Laboratoria zewnętrzne - system zewnętrzny jak na diagramie kontekstu. Structurizr wymaga węzła dla instancji systemu.
    labs = deploymentNode "Laboratoria zewnętrzne" "Poza siecią placówek SOZ (FR-INT-02)." {
        lisInst = softwareSystemInstance lis primaryGroup {
            description "Zlecenia i wyniki badań."
        }
    }

    users = deploymentNode "Urządzenia użytkowników" "Komputery i telefony pacjentów oraz personelu." {
        browser = infrastructureNode "Przeglądarka internetowa" "Uruchamia portal pacjenta i panele."
        mobileInst = containerInstance soz.mobileApp primaryGroup
    }

    # ---------- Relacje infrastrukturalne (tag "Infrastruktura" - jedyne relacje pokazywane w widokach wdrożenia) ----------
    primary.lb -> primary.az.cluster.gwInst "Kieruje ruch" {
        tags "Infrastruktura"
    }
    users.browser -> primary.web "Pobiera aplikacje webowe" {
        tags "Infrastruktura"
    }
    users.browser -> primary.lb "Wywołuje API" {
        tags "Infrastruktura"
    }
    users.mobileInst -> primary.lb "Wywołuje API" {
        tags "Infrastruktura"
    }
    primary.auditNode.auditInst -> dr.backups "Kopia zapasowa" {
        tags "Infrastruktura"
    }
    primary.dbNode.dbInst -> dr.drDb "Replikuje dane" {
        tags "Infrastruktura"
    }
    primary.blobNode.blobInst -> dr.drBlob "Replikuje obiekty" {
        tags "Infrastruktura"
    }
    primary.dbNode.dbInst -> dr.backups "Kopia zapasowa" {
        tags "Infrastruktura"
    }
    primary.lb -> dr.standby "Przełącza ruch po awarii regionu" {
        tags "Infrastruktura"
    }
    # Fizyczne połączenie placówki z chmurą: tunel VPN router placówki -> brama VPN.
    hospital.vpn -> primary.vpnHub "Tunel VPN" {
        tags "Infrastruktura"
    }
    clinic.vpn -> primary.vpnHub "Tunel VPN" {
        tags "Infrastruktura"
    }
    hospital.workstations -> hospital.vpn "Korzysta z paneli przez tunel VPN" {
        tags "Infrastruktura"
    }
    hospital.workstations -> hospital.edgeNode "Odczytuje plan dnia przy braku łączności" {
        tags "Infrastruktura"
    }
    clinic.workstations -> clinic.vpn "Korzysta z paneli przez tunel VPN" {
        tags "Infrastruktura"
    }
    clinic.workstations -> clinic.edgeNode "Odczytuje plan dnia przy braku łączności" {
        tags "Infrastruktura"
    }
    # Relacje logiczne placówka <-> chmura (fizycznie przez tunel VPN). Systemy szpitalne -> Integracja
    # i Integracja -> Laboratoria są wyprowadzane z relacji modelu (model/relationships.dsl).
    primary.az.cluster.services.apptInst -> hospital.edgeNode "Przesyła plan dnia" {
        tags "Infrastruktura"
    }
    primary.az.cluster.services.apptInst -> clinic.edgeNode "Przesyła plan dnia" {
        tags "Infrastruktura"
    }
}
