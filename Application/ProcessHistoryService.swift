import Foundation

/// Gerencia o histórico de processos para análise de tendências
final class ProcessHistoryService {
    private var processHistories: [Int: ProcessHistory] = [:]
    private let maxHistorySize: Int
    private let maxAge: TimeInterval
    
    init(maxHistorySize: Int = 50, maxAge: TimeInterval = 3600) {
        self.maxHistorySize = maxHistorySize
        self.maxAge = maxAge
    }
    
    /// Adiciona uma nova leitura de processo ao histórico
    func addProcessReading(_ process: ProcessInfo) {
        let reading = ProcessReading(
            timestamp: Date(),
            cpuUsage: process.cpuUsage,
            memoryUsage: process.memoryUsage,
            threadCount: process.threadCount,
            state: process.state
        )
        
        if var existingHistory = processHistories[process.pid] {
            existingHistory = ProcessHistory(
                pid: process.pid,
                command: process.command,
                readings: Array((existingHistory.readings + [reading]).suffix(maxHistorySize))
            )
            processHistories[process.pid] = existingHistory
        } else {
            processHistories[process.pid] = ProcessHistory(
                pid: process.pid,
                command: process.command,
                readings: [reading]
            )
        }
        
        // Limpa histórico antigo
        cleanupOldHistory()
    }
    
    /// Adiciona múltiplas leituras de processos
    func addProcessReadings(_ processes: [ProcessInfo]) {
        for process in processes {
            addProcessReading(process)
        }
    }
    
    /// Obtém o histórico de um processo específico
    func getHistory(for pid: Int) -> ProcessHistory? {
        return processHistories[pid]
    }
    
    /// Obtém todos os históricos
    func getAllHistories() -> [ProcessHistory] {
        return Array(processHistories.values)
    }
    
    /// Obtém processos com tendências preocupantes
    func getConcerningTrends() -> [ProcessHistory] {
        return processHistories.values.filter { history in
            history.isGrowingMemory || history.isSpikingCpu
        }
    }
    
    /// Obtém processos com maior uso médio de CPU
    func getTopCpuConsumers(limit: Int = 10) -> [ProcessHistory] {
        return processHistories.values
            .sorted { $0.averageCpuUsage > $1.averageCpuUsage }
            .prefix(limit)
            .map { $0 }
    }
    
    /// Obtém processos com maior uso médio de memória
    func getTopMemoryConsumers(limit: Int = 10) -> [ProcessHistory] {
        return processHistories.values
            .sorted { $0.averageMemoryUsage > $1.averageMemoryUsage }
            .prefix(limit)
            .map { $0 }
    }
    
    /// Remove histórico de processos que não existem mais
    func cleanupDeadProcesses(currentPids: Set<Int>) {
        let deadPids = Set(processHistories.keys).subtracting(currentPids)
        for pid in deadPids {
            processHistories.removeValue(forKey: pid)
        }
    }
    
    /// Limpa histórico antigo
    private func cleanupOldHistory() {
        let cutoffTime = Date().addingTimeInterval(-maxAge)
        
        for (pid, history) in processHistories {
            let recentReadings = history.readings.filter { $0.timestamp > cutoffTime }
            
            if recentReadings.isEmpty {
                processHistories.removeValue(forKey: pid)
            } else {
                processHistories[pid] = ProcessHistory(
                    pid: history.pid,
                    command: history.command,
                    readings: recentReadings
                )
            }
        }
    }
    
    /// Gera relatório de tendências
    func generateTrendReport() -> String {
        let concerning = getConcerningTrends()
        let topCpu = getTopCpuConsumers(limit: 5)
        let topMemory = getTopMemoryConsumers(limit: 5)
        
        var report = """
        📊 Process Trend Report - \(Date().formatted(date: .omitted, time: .shortened))
        
        ⚠️  Concerning Trends: \(concerning.count)
        """
        
        if !concerning.isEmpty {
            report += "\n"
            for history in concerning.prefix(3) {
                let issues = [history.isGrowingMemory ? "Memory Growing" : nil,
                             history.isSpikingCpu ? "CPU Spiking" : nil]
                    .compactMap { $0 }
                    .joined(separator: ", ")
                
                report += "\n  • \(history.command) (PID: \(history.pid)) - \(issues)"
            }
        }
        
        report += "\n\n🔥 Top CPU Consumers:"
        for history in topCpu {
            report += "\n  • \(history.command): \(String(format: "%.1f%%", history.averageCpuUsage)) avg"
        }
        
        report += "\n\n💾 Top Memory Consumers:"
        for history in topMemory {
            report += "\n  • \(history.command): \(String(format: "%.1f%%", history.averageMemoryUsage)) avg"
        }
        
        return report
    }
}
