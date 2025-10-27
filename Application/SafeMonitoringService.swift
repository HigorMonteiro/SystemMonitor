import Foundation
import Darwin

// MARK: - VERSÃO SEGURA COM PROTEÇÕES

/// Gerencia uma sessão de monitoramento contínuo com proteções contra loops infinitos
final class SafeMonitoringSession {
    private let service: SystemMonitoringService
    private let interval: TimeInterval
    private let maxReadings: Int?
    private let maxDuration: TimeInterval  // Timeout absoluto
    private var currentReading: Int = 0
    private var timer: Timer?
    private var startTime: Date?
    
    var onSnapshot: ((SystemSnapshot) -> Void)?
    var onError: ((MonitoringError) -> Void)?
    var onComplete: (() -> Void)?
    
    init(
        service: SystemMonitoringService,
        interval: TimeInterval = 2.0,
        maxReadings: Int? = 10,  // Default seguro!
        maxDuration: TimeInterval = 600.0  // 10 minutos máximo
    ) {
        self.service = service
        self.interval = max(0.1, min(interval, 60.0))  // Clamp entre 0.1s e 60s
        
        // Garante que sempre há limite
        if let readings = maxReadings {
            self.maxReadings = max(1, min(readings, 1000))  // Clamp entre 1 e 1000
        } else {
            self.maxReadings = 10  // Default seguro
        }
        
        self.maxDuration = maxDuration
    }
    
    func start() {
        stop() // Garante que não há timer anterior
        startTime = Date()
        
        // Setup signal handlers para cleanup
        setupSignalHandlers()
        
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            // PROTEÇÃO 1: Timeout absoluto
            if let start = self.startTime,
               Date().timeIntervalSince(start) > self.maxDuration {
                print("\n⚠️  Safety timeout reached (\(Int(self.maxDuration))s). Stopping monitor.")
                self.stop()
                self.onComplete?()
                return
            }
            
            self.performReading()
        }
        
        // Primeira leitura imediata
        performReading()
    }
    
    func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    private func performReading() {
        currentReading += 1
        
        // PROTEÇÃO 2: Limite de leituras
        if let max = maxReadings, currentReading > max {
            stop()
            onComplete?()
            return
        }
        
        // Coleta snapshot
        let result = service.collectSnapshot()
        
        switch result {
        case .success(let snapshot):
            onSnapshot?(snapshot)
            
        case .failure(let error):
            onError?(error)
        }
    }
    
    private func setupSignalHandlers() {
        // Captura Ctrl+C (SIGINT)
        signal(SIGINT) { _ in
            print("\n\n⚠️  Interrupted by user (Ctrl+C). Cleaning up...")
            exit(0)
        }
        
        // Captura SIGTERM
        signal(SIGTERM) { _ in
            print("\n\n⚠️  Terminated by system. Cleaning up...")
            exit(0)
        }
    }
}

// MARK: - Process Lock (previne múltiplas instâncias)

final class ProcessLock {
    private let pidFilePath: String
    private var acquired = false
    
    init(name: String = "system_monitor") {
        self.pidFilePath = "/tmp/\(name).pid"
    }
    
    func tryAcquire() -> Bool {
        // Verifica se já existe instância rodando
        if FileManager.default.fileExists(atPath: pidFilePath) {
            if let pidString = try? String(contentsOfFile: pidFilePath),
               let pid = Int32(pidString.trimmingCharacters(in: .whitespacesAndNewlines)) {
                
                // Verifica se processo ainda está vivo
                if kill(pid, 0) == 0 {
                    print("⚠️  Another instance is already running (PID: \(pid))")
                    print("💡 Use 'kill \(pid)' to stop it, or wait for it to finish.")
                    return false
                } else {
                    // Processo morto, remove PID file antigo
                    print("🧹 Cleaning up stale PID file...")
                    try? FileManager.default.removeItem(atPath: pidFilePath)
                }
            }
        }
        
        // Cria novo PID file
        let pid = getpid()
        do {
            try "\(pid)".write(toFile: pidFilePath, atomically: true, encoding: .utf8)
            acquired = true
            return true
        } catch {
            print("⚠️  Warning: Could not create PID file: \(error)")
            // Continua mesmo assim (non-fatal)
            return true
        }
    }
    
    func release() {
        if acquired {
            try? FileManager.default.removeItem(atPath: pidFilePath)
            acquired = false
        }
    }
    
    deinit {
        release()
    }
}

// MARK: - Argument Validator

struct MonitorConfiguration {
    let mode: String
    let readings: Int
    let interval: TimeInterval
    let allowMultiple: Bool
    
    static func parse(from arguments: [String]) -> MonitorConfiguration {
        var mode = "continuous"
        var readings = 10  // Default seguro
        var interval: TimeInterval = 2.0
        var allowMultiple = false
        
        // Parse mode
        if arguments.contains("--quick") || arguments.contains("-q") {
            mode = "quick"
            readings = 1  // Quick = apenas 1 leitura
        }
        
        // Parse readings
        if let readingsIndex = arguments.firstIndex(of: "--readings"),
           readingsIndex + 1 < arguments.count,
           let value = Int(arguments[readingsIndex + 1]) {
            
            if value <= 0 {
                print("⚠️  Invalid --readings value (\(value)). Using default: 10")
                readings = 10
            } else if value > 1000 {
                print("⚠️  Too many readings (\(value)). Capped at 1000 for safety.")
                readings = 1000
            } else {
                readings = value
            }
        }
        
        // Parse interval
        if let intervalIndex = arguments.firstIndex(of: "--interval"),
           intervalIndex + 1 < arguments.count,
           let value = Double(arguments[intervalIndex + 1]) {
            
            if value < 0.1 {
                print("⚠️  Interval too short (\(value)s). Using 0.1s minimum.")
                interval = 0.1
            } else if value > 60.0 {
                print("⚠️  Interval too long (\(value)s). Using 60s maximum.")
                interval = 60.0
            } else {
                interval = value
            }
        }
        
        // Parse allow-multiple flag
        if arguments.contains("--allow-multiple") {
            allowMultiple = true
        }
        
        return MonitorConfiguration(
            mode: mode,
            readings: readings,
            interval: interval,
            allowMultiple: allowMultiple
        )
    }
    
    func summary() -> String {
        """
        Configuration:
          Mode: \(mode)
          Readings: \(readings)
          Interval: \(String(format: "%.1f", interval))s
          Total duration: ~\(Int(Double(readings) * interval))s
        """
    }
}

// MARK: - Safe Main Function

func runSafeMonitoring(config: MonitorConfiguration) {
    // PROTEÇÃO: Process lock
    let lock = ProcessLock(name: "system_monitor")
    
    if !config.allowMultiple && !lock.tryAcquire() {
        exit(1)
    }
    
    // Cleanup ao sair
    defer {
        lock.release()
    }
    
    print("""
    ╔═══════════════════════════════════════════════════════════════════╗
    ║  🖥️  MACBOOK AIR PERFORMANCE MONITOR (Safe Mode)                  ║
    ╚═══════════════════════════════════════════════════════════════════╝
    
    \(config.summary())
    
    💡 Press Ctrl+C to stop safely at any time
    
    """)
    
    let service = createMonitoringService()
    let session = SafeMonitoringSession(
        service: service,
        interval: config.interval,
        maxReadings: config.readings,
        maxDuration: 600.0  // 10 min máximo
    )
    
    let presenter = ConsoleSnapshotPresenter(showDetailedProcesses: true)
    
    session.onSnapshot = { snapshot in
        let output = presenter.present(snapshot)
        print(output)
        
        // Alerta se CPU está crítica
        if snapshot.cpuReading.isHighUsage {
            print("\n🚨 ALERT: High CPU usage! Consider closing heavy applications.\n")
        }
    }
    
    session.onError = { error in
        print("❌ Error: \(error.localizedDescription)")
    }
    
    session.onComplete = {
        print("""
        
        ╔═══════════════════════════════════════════════════════════════════╗
        ║  ✅ Monitoring completed successfully!                            ║
        ╚═══════════════════════════════════════════════════════════════════╝
        """)
        lock.release()
        exit(0)
    }
    
    session.start()
    
    // Mantém o programa rodando
    RunLoop.main.run()
}
