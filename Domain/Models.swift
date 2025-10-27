import Foundation

// MARK: - Domain Models

/// Representa uma leitura instantânea de CPU
struct CPUReading {
    let timestamp: Date
    let usagePercentage: Double
    let userTicks: Double
    let systemTicks: Double
    
    var isHighUsage: Bool {
        usagePercentage > 70.0
    }
}

/// Representa um processo em execução
struct ProcessInfo {
    let pid: Int
    let cpuUsage: Double
    let memoryUsage: Double
    let command: String
    let threadCount: Int
    let state: ProcessState
    let parentPid: Int?
    let startTime: Date?
    
    var isResourceIntensive: Bool {
        cpuUsage > 50.0 || memoryUsage > 20.0
    }
    
    var isZombie: Bool {
        state == .zombie
    }
    
    var isOrphan: Bool {
        parentPid == 1 // Processo órfão tem PPID = 1 (init)
    }
    
    var isCritical: Bool {
        // Processos críticos do sistema
        ["kernel_task", "launchd", "WindowServer", "Dock"].contains(command)
    }
}

/// Estados possíveis de um processo
enum ProcessState: String, CaseIterable {
    case running = "R"
    case sleeping = "S"
    case uninterruptibleSleep = "D"
    case zombie = "Z"
    case stopped = "T"
    case traced = "t"
    case paging = "W"
    case unknown = "?"
    
    var description: String {
        switch self {
        case .running: return "Running"
        case .sleeping: return "Sleeping"
        case .uninterruptibleSleep: return "Uninterruptible Sleep"
        case .zombie: return "Zombie"
        case .stopped: return "Stopped"
        case .traced: return "Traced"
        case .paging: return "Paging"
        case .unknown: return "Unknown"
        }
    }
}

/// Histórico de um processo para análise de tendências
struct ProcessHistory {
    let pid: Int
    let command: String
    let readings: [ProcessReading]
    
    var averageCpuUsage: Double {
        guard !readings.isEmpty else { return 0.0 }
        return readings.map { $0.cpuUsage }.reduce(0, +) / Double(readings.count)
    }
    
    var averageMemoryUsage: Double {
        guard !readings.isEmpty else { return 0.0 }
        return readings.map { $0.memoryUsage }.reduce(0, +) / Double(readings.count)
    }
    
    var isGrowingMemory: Bool {
        guard readings.count >= 3 else { return false }
        let recent = readings.suffix(3)
        let older = readings.prefix(3)
        
        let recentAvg = recent.map { $0.memoryUsage }.reduce(0, +) / Double(recent.count)
        let olderAvg = older.map { $0.memoryUsage }.reduce(0, +) / Double(older.count)
        
        return recentAvg > olderAvg * 1.2 // 20% de crescimento
    }
    
    var isSpikingCpu: Bool {
        guard readings.count >= 2 else { return false }
        let last = readings.last!.cpuUsage
        let previous = readings[readings.count - 2].cpuUsage
        
        return last > previous * 2.0 // Dobrou o uso de CPU
    }
}

/// Leitura individual de um processo
struct ProcessReading {
    let timestamp: Date
    let cpuUsage: Double
    let memoryUsage: Double
    let threadCount: Int
    let state: ProcessState
}

/// Análise de processos problemáticos
struct ProcessAnalysis {
    let zombieProcesses: [ProcessInfo]
    let orphanProcesses: [ProcessInfo]
    let highThreadCountProcesses: [ProcessInfo]
    let longRunningProcesses: [ProcessInfo]
    let totalProcesses: Int
    
    var hasIssues: Bool {
        !zombieProcesses.isEmpty || !orphanProcesses.isEmpty || !highThreadCountProcesses.isEmpty
    }
    
    var summary: String {
        """
        🔍 Process Analysis:
        Zombies: \(zombieProcesses.count) | Orphans: \(orphanProcesses.count)
        High Thread Count: \(highThreadCountProcesses.count) | Long Running: \(longRunningProcesses.count)
        Total Processes: \(totalProcesses)
        """
    }
}

/// Tendência de uso de recursos de um processo
struct ProcessTrend {
    let pid: Int
    let command: String
    let averageCpuUsage: Double
    let averageMemoryUsage: Double
    let isGrowingMemory: Bool
    let isSpikingCpu: Bool
    let trendDirection: TrendDirection
    
    var needsAttention: Bool {
        isGrowingMemory || isSpikingCpu || trendDirection == .increasing
    }
}

/// Direção da tendência de uso de recursos
enum TrendDirection {
    case increasing
    case decreasing
    case stable
    
    var emoji: String {
        switch self {
        case .increasing: return "📈"
        case .decreasing: return "📉"
        case .stable: return "➡️"
        }
    }
}

/// Snapshot completo do sistema
struct SystemSnapshot {
    let timestamp: Date
    let cpuReading: CPUReading
    let topProcesses: [ProcessInfo]
    let totalProcesses: Int
    let zombieProcesses: [ProcessInfo]
    let orphanProcesses: [ProcessInfo]
    let criticalProcesses: [ProcessInfo]
    
    var summary: String {
        """
        📊 System Snapshot - \(timestamp.formatted(date: .omitted, time: .shortened))
        CPU: \(String(format: "%.1f%%", cpuReading.usagePercentage)) \(cpuReading.isHighUsage ? "⚠️" : "✅")
        Processes: \(topProcesses.count)/\(totalProcesses) | Zombies: \(zombieProcesses.count) | Orphans: \(orphanProcesses.count)
        Heavy Tasks: \(topProcesses.filter { $0.isResourceIntensive }.count) | Critical: \(criticalProcesses.count)
        """
    }
    
    var hasIssues: Bool {
        !zombieProcesses.isEmpty || !orphanProcesses.isEmpty || cpuReading.isHighUsage
    }
}

/// Resultado de uma operação de monitoramento
enum MonitoringResult<T> {
    case success(T)
    case failure(MonitoringError)
}

/// Erros possíveis no monitoramento
enum MonitoringError: Error, LocalizedError {
    case systemCallFailed(String)
    case parsingFailed(String)
    case permissionDenied
    
    var errorDescription: String? {
        switch self {
        case .systemCallFailed(let detail):
            return "System call failed: \(detail)"
        case .parsingFailed(let detail):
            return "Failed to parse data: \(detail)"
        case .permissionDenied:
            return "Permission denied to access system information"
        }
    }
}
