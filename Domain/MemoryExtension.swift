import Foundation
import Darwin

// MARK: - EXTENSÃO: Monitoramento de Memória
// Este arquivo mostra como a arquitetura limpa facilita adicionar novas funcionalidades

// STEP 1: Adicione o modelo no Domain
struct MemoryReading {
    let timestamp: Date
    let totalGB: Double
    let usedGB: Double
    let freeGB: Double
    let cachedGB: Double
    
    var usagePercentage: Double {
        guard totalGB > 0 else { return 0.0 }
        return (usedGB / totalGB) * 100.0
    }
    
    var isLowMemory: Bool {
        usagePercentage > 85.0
    }
    
    var summary: String {
        """
        Memory: \(String(format: "%.1f%%", usagePercentage)) - \
        \(String(format: "%.1f", usedGB))GB/\(String(format: "%.1f", totalGB))GB used
        """
    }
}

// STEP 2: Crie o protocolo e implementação no Infrastructure

protocol MemoryMetricsCollector {
    func collect() -> MonitoringResult<MemoryReading>
}

final class HostMemoryMetricsCollector: MemoryMetricsCollector {
    func collect() -> MonitoringResult<MemoryReading> {
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        
        let kernReturn = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        
        guard kernReturn == KERN_SUCCESS else {
            return .failure(.systemCallFailed("host_statistics64 returned \(kernReturn)"))
        }
        
        // Get page size
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let pageSizeGB = Double(pageSize) / (1024.0 * 1024.0 * 1024.0)
        
        // Calculate memory in GB
        let free = Double(stats.free_count) * pageSizeGB
        let active = Double(stats.active_count) * pageSizeGB
        let inactive = Double(stats.inactive_count) * pageSizeGB
        let wired = Double(stats.wire_count) * pageSizeGB
        let compressed = Double(stats.compressor_page_count) * pageSizeGB
        
        // Get total physical memory
        var size: mach_msg_type_number_t = HOST_BASIC_INFO_COUNT
        var hostInfo = host_basic_info()
        let result = withUnsafeMutablePointer(to: &hostInfo) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                host_info(mach_host_self(), HOST_BASIC_INFO, $0, &size)
            }
        }
        
        guard result == KERN_SUCCESS else {
            return .failure(.systemCallFailed("host_info returned \(result)"))
        }
        
        let totalGB = Double(hostInfo.max_mem) / (1024.0 * 1024.0 * 1024.0)
        let usedGB = active + wired + compressed
        let cachedGB = inactive
        
        return .success(MemoryReading(
            timestamp: Date(),
            totalGB: totalGB,
            usedGB: usedGB,
            freeGB: free,
            cachedGB: cachedGB
        ))
    }
}

// STEP 3: Mock para testes
final class MockMemoryMetricsCollector: MemoryMetricsCollector {
    var mockResult: MonitoringResult<MemoryReading> = .success(MemoryReading(
        timestamp: Date(),
        totalGB: 8.0,
        usedGB: 5.5,
        freeGB: 2.5,
        cachedGB: 1.2
    ))
    
    func collect() -> MonitoringResult<MemoryReading> {
        return mockResult
    }
}

// STEP 4: Estenda o SystemSnapshot
struct EnhancedSystemSnapshot {
    let timestamp: Date
    let cpuReading: CPUReading
    let memoryReading: MemoryReading
    let topProcesses: [ProcessInfo]
    let totalProcesses: Int
    
    var needsAttention: Bool {
        cpuReading.isHighUsage || memoryReading.isLowMemory
    }
    
    var summary: String {
        """
        📊 Enhanced System Snapshot - \(timestamp.formatted(date: .omitted, time: .shortened))
        CPU: \(String(format: "%.1f%%", cpuReading.usagePercentage)) \(cpuReading.isHighUsage ? "⚠️" : "✅")
        \(memoryReading.summary) \(memoryReading.isLowMemory ? "⚠️" : "✅")
        Top Processes: \(topProcesses.count)/\(totalProcesses)
        Status: \(needsAttention ? "⚠️  Needs Attention" : "✅ Healthy")
        """
    }
}

// STEP 5: Estenda o Service
final class EnhancedSystemMonitoringService {
    private let cpuCollector: CPUMetricsCollector
    private let memoryCollector: MemoryMetricsCollector
    private let processCollector: ProcessMetricsCollector
    private let topProcessLimit: Int
    
    init(
        cpuCollector: CPUMetricsCollector,
        memoryCollector: MemoryMetricsCollector,
        processCollector: ProcessMetricsCollector,
        topProcessLimit: Int = 10
    ) {
        self.cpuCollector = cpuCollector
        self.memoryCollector = memoryCollector
        self.processCollector = processCollector
        self.topProcessLimit = topProcessLimit
    }
    
    func collectEnhancedSnapshot() -> MonitoringResult<EnhancedSystemSnapshot> {
        // CPU
        guard case .success(let cpuReading) = cpuCollector.collect() else {
            return .failure(.systemCallFailed("Failed to collect CPU"))
        }
        
        // Memory
        guard case .success(let memoryReading) = memoryCollector.collect() else {
            return .failure(.systemCallFailed("Failed to collect memory"))
        }
        
        // Processes
        guard case .success(let allProcesses) = processCollector.collectAllProcesses() else {
            return .failure(.systemCallFailed("Failed to collect processes"))
        }
        
        let topProcesses = Array(allProcesses
            .sorted { $0.cpuUsage > $1.cpuUsage }
            .prefix(topProcessLimit))
        
        return .success(EnhancedSystemSnapshot(
            timestamp: Date(),
            cpuReading: cpuReading,
            memoryReading: memoryReading,
            topProcesses: topProcesses,
            totalProcesses: allProcesses.count
        ))
    }
}

// STEP 6: Novo Presenter
final class EnhancedConsolePresenter {
    private var readingCounter: Int = 0
    
    func present(_ snapshot: EnhancedSystemSnapshot) -> String {
        readingCounter += 1
        
        return """
        
        ╔════════════════════════════════════════════════════════════════╗
        ║  📊 ENHANCED MONITOR - Leitura #\(readingCounter)
        ║  🕐 \(formatTimestamp(snapshot.timestamp))
        ╚════════════════════════════════════════════════════════════════╝
        
        🔥 CPU USAGE: \(String(format: "%.1f%%", snapshot.cpuReading.usagePercentage))
        \(progressBar(snapshot.cpuReading.usagePercentage, width: 40))
        
        💾 MEMORY USAGE: \(String(format: "%.1f%%", snapshot.memoryReading.usagePercentage))
        \(progressBar(snapshot.memoryReading.usagePercentage, width: 40))
        Used: \(String(format: "%.1f", snapshot.memoryReading.usedGB))GB / \(String(format: "%.1f", snapshot.memoryReading.totalGB))GB
        
        🔍 TOP PROCESSES:
        \(formatTopProcesses(snapshot.topProcesses))
        
        \(snapshot.needsAttention ? "⚠️  System needs attention!" : "✅ System running healthy")
        """
    }
    
    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
    
    private func progressBar(_ percentage: Double, width: Int) -> String {
        let filled = Int((percentage / 100.0) * Double(width))
        let empty = width - filled
        return "[\(String(repeating: "█", count: filled))\(String(repeating: "░", count: empty))]"
    }
    
    private func formatTopProcesses(_ processes: [ProcessInfo]) -> String {
        processes.prefix(5).enumerated().map { index, process in
            let alert = process.isResourceIntensive ? "⚠️ " : "   "
            return "\(alert)\(index + 1). \(process.command) - CPU: \(String(format: "%.1f%%", process.cpuUsage))"
        }.joined(separator: "\n")
    }
}

// STEP 7: Teste unitário
func testMemoryReading() {
    let reading = MemoryReading(
        timestamp: Date(),
        totalGB: 8.0,
        usedGB: 7.0,
        freeGB: 1.0,
        cachedGB: 0.5
    )
    
    assert(reading.usagePercentage == 87.5, "Memory usage calculation should be correct")
    assert(reading.isLowMemory == true, "87.5% should trigger low memory alert")
    print("✅ testMemoryReading passed")
}

// STEP 8: Exemplo de uso
func runEnhancedMonitor() {
    print("🚀 Starting Enhanced Monitor with Memory Tracking...\n")
    
    let cpuCollector = HostCPUMetricsCollector()
    let memoryCollector = HostMemoryMetricsCollector()
    let processCollector = PSProcessMetricsCollector()
    
    let service = EnhancedSystemMonitoringService(
        cpuCollector: cpuCollector,
        memoryCollector: memoryCollector,
        processCollector: processCollector
    )
    
    let presenter = EnhancedConsolePresenter()
    
    // Quick snapshot
    let result = service.collectEnhancedSnapshot()
    
    switch result {
    case .success(let snapshot):
        print(presenter.present(snapshot))
        
    case .failure(let error):
        print("❌ Error: \(error.localizedDescription)")
    }
}

// Descomente para testar:
// testMemoryReading()
// runEnhancedMonitor()

/*
 ╔════════════════════════════════════════════════════════════════════╗
 ║  📚 O QUE ESTE EXEMPLO ENSINA                                      ║
 ╚════════════════════════════════════════════════════════════════════╝
 
 ✅ Como adicionar nova funcionalidade (memória) sem quebrar código existente
 ✅ Como a separação em camadas facilita testes (cada parte é testável)
 ✅ Como usar protocolos para permitir mocks
 ✅ Como estender modelos mantendo Single Responsibility
 
 🎯 PRÓXIMOS PASSOS:
 
 1. Adicione temperatura da CPU
 2. Adicione uso de disco
 3. Adicione uso de rede
 4. Crie um dashboard completo!
 
 Cada adição segue o mesmo padrão:
 Domain → Infrastructure → Application → Presentation → Tests
 
 ═══════════════════════════════════════════════════════════════════
*/
