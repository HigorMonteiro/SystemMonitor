import Foundation

// MARK: - Application Service (Use Case)

/// Orquestra a coleta de métricas do sistema
final class SystemMonitoringService {
    private let cpuCollector: CPUMetricsCollector
    private let processCollector: ProcessMetricsCollector
    private let topProcessLimit: Int
    
    init(
        cpuCollector: CPUMetricsCollector,
        processCollector: ProcessMetricsCollector,
        topProcessLimit: Int = 10
    ) {
        self.cpuCollector = cpuCollector
        self.processCollector = processCollector
        self.topProcessLimit = topProcessLimit
    }
    
    /// Coleta um snapshot completo do sistema
    func collectSnapshot() -> MonitoringResult<SystemSnapshot> {
        // Coleta CPU
        let cpuResult = cpuCollector.collect()
        guard case .success(let cpuReading) = cpuResult else {
            if case .failure(let error) = cpuResult {
                return .failure(error)
            }
            return .failure(.systemCallFailed("Unknown CPU error"))
        }
        
        // Coleta processos
        let processesResult = processCollector.collectAllProcesses()
        guard case .success(let allProcesses) = processesResult else {
            if case .failure(let error) = processesResult {
                return .failure(error)
            }
            return .failure(.systemCallFailed("Unknown process error"))
        }
        
        let topProcesses = Array(allProcesses
            .sorted { $0.cpuUsage > $1.cpuUsage }
            .prefix(topProcessLimit))
        
        let zombieProcesses = allProcesses.filter { $0.isZombie }
        let orphanProcesses = allProcesses.filter { $0.isOrphan }
        let criticalProcesses = allProcesses.filter { $0.isCritical }
        
        let snapshot = SystemSnapshot(
            timestamp: Date(),
            cpuReading: cpuReading,
            topProcesses: topProcesses,
            totalProcesses: allProcesses.count,
            zombieProcesses: zombieProcesses,
            orphanProcesses: orphanProcesses,
            criticalProcesses: criticalProcesses
        )
        
        return .success(snapshot)
    }
    
    /// Identifica processos que estão consumindo muitos recursos
    func identifyResourceHogs() -> MonitoringResult<[ProcessInfo]> {
        let processesResult = processCollector.collectAllProcesses()
        
        guard case .success(let processes) = processesResult else {
            if case .failure(let error) = processesResult {
                return .failure(error)
            }
            return .failure(.systemCallFailed("Unknown process error"))
        }
        
        let hogs = processes
            .filter { $0.isResourceIntensive }
            .sorted { $0.cpuUsage > $1.cpuUsage }
        
        return .success(hogs)
    }
    
    /// Identifica processos com problemas específicos
    func identifyProblematicProcesses() -> MonitoringResult<ProcessAnalysis> {
        let processesResult = processCollector.collectAllProcesses()
        
        guard case .success(let processes) = processesResult else {
            if case .failure(let error) = processesResult {
                return .failure(error)
            }
            return .failure(.systemCallFailed("Unknown process error"))
        }
        
        let zombies = processes.filter { $0.isZombie }
        let orphans = processes.filter { $0.isOrphan }
        let highThreadCount = processes.filter { $0.threadCount > 50 }
        let longRunning = processes.filter { 
            guard let startTime = $0.startTime else { return false }
            return Date().timeIntervalSince(startTime) > 3600 // 1 hora
        }
        
        let analysis = ProcessAnalysis(
            zombieProcesses: zombies,
            orphanProcesses: orphans,
            highThreadCountProcesses: highThreadCount,
            longRunningProcesses: longRunning,
            totalProcesses: processes.count
        )
        
        return .success(analysis)
    }
    
    /// Analisa tendências de uso de recursos por processo
    func analyzeResourceTrends(history: [ProcessHistory]) -> MonitoringResult<[ProcessTrend]> {
        let trends = history.compactMap { processHistory -> ProcessTrend? in
            guard processHistory.readings.count >= 3 else { return nil }
            
            let trend = ProcessTrend(
                pid: processHistory.pid,
                command: processHistory.command,
                averageCpuUsage: processHistory.averageCpuUsage,
                averageMemoryUsage: processHistory.averageMemoryUsage,
                isGrowingMemory: processHistory.isGrowingMemory,
                isSpikingCpu: processHistory.isSpikingCpu,
                trendDirection: determineTrendDirection(processHistory)
            )
            
            return trend
        }
        
        return .success(trends)
    }
    
    private func determineTrendDirection(_ history: ProcessHistory) -> TrendDirection {
        guard history.readings.count >= 3 else { return .stable }
        
        let recent = history.readings.suffix(3)
        let older = history.readings.prefix(3)
        
        let recentAvgCpu = recent.map { $0.cpuUsage }.reduce(0, +) / Double(recent.count)
        let olderAvgCpu = older.map { $0.cpuUsage }.reduce(0, +) / Double(older.count)
        
        let recentAvgMem = recent.map { $0.memoryUsage }.reduce(0, +) / Double(recent.count)
        let olderAvgMem = older.map { $0.memoryUsage }.reduce(0, +) / Double(older.count)
        
        if recentAvgCpu > olderAvgCpu * 1.2 || recentAvgMem > olderAvgMem * 1.2 {
            return .increasing
        } else if recentAvgCpu < olderAvgCpu * 0.8 || recentAvgMem < olderAvgMem * 0.8 {
            return .decreasing
        } else {
            return .stable
        }
    }
}

// MARK: - Monitoring Session (para monitoramento contínuo)

/// Gerencia uma sessão de monitoramento contínuo
final class MonitoringSession {
    private let service: SystemMonitoringService
    private let interval: TimeInterval
    private let maxReadings: Int?
    private var currentReading: Int = 0
    private var timer: Timer?
    
    var onSnapshot: ((SystemSnapshot) -> Void)?
    var onError: ((MonitoringError) -> Void)?
    var onComplete: (() -> Void)?
    
    init(
        service: SystemMonitoringService,
        interval: TimeInterval = 2.0,
        maxReadings: Int? = nil
    ) {
        self.service = service
        self.interval = interval
        self.maxReadings = maxReadings
    }
    
    func start() {
        stop() // Garante que não há timer anterior
        
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.performReading()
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
        
        // Verifica se atingiu o limite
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
}
