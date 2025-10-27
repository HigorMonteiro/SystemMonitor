import Foundation

// MARK: - Dependency Injection & Composition Root

func createMonitoringService() -> SystemMonitoringService {
    let cpuCollector = HostCPUMetricsCollector()
    let processCollector = PSProcessMetricsCollector()
    
    return SystemMonitoringService(
        cpuCollector: cpuCollector,
        processCollector: processCollector,
        topProcessLimit: 10
    )
}

// MARK: - Main Program

func runContinuousMonitoring(readings: Int = 10, interval: TimeInterval = 2.0) {
    print("""
    ╔═══════════════════════════════════════════════════════════════════╗
    ║                                                                   ║
    ║  🖥️  MACBOOK AIR PERFORMANCE MONITOR                              ║
    ║                                                                   ║
    ║  Monitorando: CPU + Processos + Estados + Threads               ║
    ║  Detecção: Zombies + Orphans + Tendências                        ║
    ║  Intervalo: \(String(format: "%.1f", interval))s | Leituras: \(readings)                              ║
    ║                                                                   ║
    ║  Pressione Ctrl+C para parar a qualquer momento                  ║
    ║                                                                   ║
    ╚═══════════════════════════════════════════════════════════════════╝
    """)
    
    let service = createMonitoringService()
    let session = MonitoringSession(
        service: service,
        interval: interval,
        maxReadings: readings
    )
    
    let presenter = ConsoleSnapshotPresenter(showDetailedProcesses: true)
    
    session.onSnapshot = { snapshot in
        let output = presenter.present(snapshot)
        print(output)
        
        // Alertas inteligentes
        if snapshot.hasIssues {
            print("\n🚨 ALERTAS:")
            if snapshot.cpuReading.isHighUsage {
                print("   • CPU em uso elevado! Considere fechar aplicações pesadas.")
            }
            if !snapshot.zombieProcesses.isEmpty {
                print("   • Processos zombies detectados: \(snapshot.zombieProcesses.count)")
            }
            if !snapshot.orphanProcesses.isEmpty {
                print("   • Processos órfãos detectados: \(snapshot.orphanProcesses.count)")
            }
            print()
        }
    }
    
    session.onError = { error in
        print("❌ Erro: \(error.localizedDescription)")
    }
    
    session.onComplete = {
        print("""
        
        ╔═══════════════════════════════════════════════════════════════════╗
        ║  ✅ Monitoramento concluído!                                      ║
        ╚═══════════════════════════════════════════════════════════════════╝
        """)
        exit(0)
    }
    
    session.start()
    
    // Mantém o programa rodando
    RunLoop.main.run()
}

// MARK: - Quick Check Mode

func runQuickCheck() {
    print("🔍 Quick Check - Estado atual do sistema...\n")
    
    let service = createMonitoringService()
    let presenter = ConsoleSnapshotPresenter(showDetailedProcesses: true)
    
    let result = service.collectSnapshot()
    
    switch result {
    case .success(let snapshot):
        print(presenter.present(snapshot))
        
        // Identifica resource hogs
        let hogsResult = service.identifyResourceHogs()
        if case .success(let hogs) = hogsResult, !hogs.isEmpty {
            print("""
            
            ⚠️  PROCESSOS PESADOS DETECTADOS:
            """)
            for hog in hogs.prefix(5) {
                print("   • \(hog.command) - CPU: \(String(format: "%.1f%%", hog.cpuUsage))")
            }
        }
        
    case .failure(let error):
        print("❌ Erro ao coletar dados: \(error.localizedDescription)")
    }
}

// MARK: - Advanced Analysis Mode

func runAdvancedAnalysis() {
    print("🔬 Advanced Process Analysis - Análise detalhada de processos...\n")
    
    let service = createMonitoringService()
    let historyService = ProcessHistoryService()
    let trendPresenter = ProcessTrendPresenter()
    
    // Coleta múltiplas leituras para análise de tendências
    print("📊 Coletando dados para análise de tendências...")
    
    for i in 1...5 {
        let result = service.collectSnapshot()
        if case .success(let snapshot) = result {
            historyService.addProcessReadings(snapshot.topProcesses)
            print("   Leitura \(i)/5 concluída")
            Thread.sleep(forTimeInterval: 1.0)
        }
    }
    
    // Análise de processos problemáticos
    let analysisResult = service.identifyProblematicProcesses()
    if case .success(let analysis) = analysisResult {
        print(trendPresenter.presentProcessAnalysis(analysis))
    }
    
    // Análise de tendências
    let histories = historyService.getAllHistories()
    let trendsResult = service.analyzeResourceTrends(history: histories)
    if case .success(let trends) = trendsResult {
        print(trendPresenter.presentTrends(trends))
    }
    
    // Relatório de tendências
    print(historyService.generateTrendReport())
}

// MARK: - CLI Arguments Handler

func parseArguments() -> (mode: String, readings: Int, interval: TimeInterval) {
    let arguments = CommandLine.arguments
    
    var mode = "continuous"
    var readings = 10
    var interval: TimeInterval = 2.0
    
    if arguments.contains("--quick") || arguments.contains("-q") {
        mode = "quick"
    } else if arguments.contains("--advanced") || arguments.contains("-a") {
        mode = "advanced"
    }
    
    if let readingsIndex = arguments.firstIndex(of: "--readings"),
       readingsIndex + 1 < arguments.count,
       let value = Int(arguments[readingsIndex + 1]) {
        readings = value
    }
    
    if let intervalIndex = arguments.firstIndex(of: "--interval"),
       intervalIndex + 1 < arguments.count,
       let value = Double(arguments[intervalIndex + 1]) {
        interval = value
    }
    
    return (mode, readings, interval)
}

// MARK: - Entry Point

let config = parseArguments()

switch config.mode {
case "quick":
    runQuickCheck()
case "advanced":
    runAdvancedAnalysis()
case "continuous":
    runContinuousMonitoring(readings: config.readings, interval: config.interval)
default:
    runContinuousMonitoring()
}
