import Foundation
import Darwin

// MARK: - Protocols (Interfaces para TDD)

/// Contrato para coletor de métricas de CPU
protocol CPUMetricsCollector {
    func collect() -> MonitoringResult<CPUReading>
}

/// Contrato para coletor de processos
protocol ProcessMetricsCollector {
    func collectTopProcesses(limit: Int) -> MonitoringResult<[ProcessInfo]>
    func collectAllProcesses() -> MonitoringResult<[ProcessInfo]>
}

// MARK: - Implementations

/// Implementação real do coletor de CPU usando host_statistics
final class HostCPUMetricsCollector: CPUMetricsCollector {
    private var previousCpuInfo: host_cpu_load_info?
    
    func collect() -> MonitoringResult<CPUReading> {
        var hostInfo = host_cpu_load_info()
        var size = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size
        )
        
        let kernReturn = withUnsafeMutablePointer(to: &hostInfo) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &size)
            }
        }
        
        guard kernReturn == KERN_SUCCESS else {
            return .failure(.systemCallFailed("host_statistics returned \(kernReturn)"))
        }
        
        // Primeira leitura
        guard let prevInfo = previousCpuInfo else {
            previousCpuInfo = hostInfo
            return .success(CPUReading(
                timestamp: Date(),
                usagePercentage: 0.0,
                userTicks: 0.0,
                systemTicks: 0.0
            ))
        }
        
        let userTicks = Double(hostInfo.cpu_ticks.0 - prevInfo.cpu_ticks.0)
        let systemTicks = Double(hostInfo.cpu_ticks.1 - prevInfo.cpu_ticks.1)
        let idleTicks = Double(hostInfo.cpu_ticks.2 - prevInfo.cpu_ticks.2)
        let niceTicks = Double(hostInfo.cpu_ticks.3 - prevInfo.cpu_ticks.3)
        
        let totalTicks = userTicks + systemTicks + idleTicks + niceTicks
        
        previousCpuInfo = hostInfo
        
        guard totalTicks > 0 else {
            return .success(CPUReading(
                timestamp: Date(),
                usagePercentage: 0.0,
                userTicks: 0.0,
                systemTicks: 0.0
            ))
        }
        
        let usagePercentage = ((userTicks + systemTicks) / totalTicks) * 100.0
        
        return .success(CPUReading(
            timestamp: Date(),
            usagePercentage: usagePercentage,
            userTicks: userTicks,
            systemTicks: systemTicks
        ))
    }
}

/// Implementação usando comando `ps` do sistema
final class PSProcessMetricsCollector: ProcessMetricsCollector {
    func collectTopProcesses(limit: Int) -> MonitoringResult<[ProcessInfo]> {
        switch collectAllProcesses() {
        case .success(let processes):
            let sorted = processes
                .sorted { $0.cpuUsage > $1.cpuUsage }
                .prefix(limit)
            return .success(Array(sorted))
            
        case .failure(let error):
            return .failure(error)
        }
    }
    
    func collectAllProcesses() -> MonitoringResult<[ProcessInfo]> {
        let task = Process()
        let pipe = Pipe()
        
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-Ao", "pid=,pcpu=,pmem=,comm="]
        task.standardOutput = pipe
        task.standardError = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            guard task.terminationStatus == 0 else {
                return .failure(.systemCallFailed("ps command failed with status \(task.terminationStatus)"))
            }
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else {
                return .failure(.parsingFailed("Could not decode ps output"))
            }
            
            let processes = parseProcessOutput(output)
            return .success(processes)
            
        } catch {
            return .failure(.systemCallFailed(error.localizedDescription))
        }
    }
    
    private func parseProcessOutput(_ output: String) -> [ProcessInfo] {
        let lines = output.split(separator: "\n")
        
        return lines.compactMap { line -> ProcessInfo? in
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            
            guard parts.count >= 4,
                  let pid = Int(parts[0]),
                  let cpu = Double(parts[1]),
                  let mem = Double(parts[2]) else {
                return nil
            }
            
            let command = String(parts[3])
            
            return ProcessInfo(
                pid: pid,
                cpuUsage: cpu,
                memoryUsage: mem,
                command: command,
                threadCount: 1,
                state: .unknown,
                parentPid: nil,
                startTime: nil
            )
        }
    }
    
    private func parseStartTime(_ timeString: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM dd HH:mm"
        formatter.locale = Locale(identifier: "en_US")
        
        // Add current year since ps doesn't include it
        let currentYear = Calendar.current.component(.year, from: Date())
        let fullTimeString = "\(timeString) \(currentYear)"
        
        formatter.dateFormat = "MMM dd HH:mm yyyy"
        return formatter.date(from: fullTimeString)
    }
}

// MARK: - Mock Implementations (para testes)

final class MockCPUMetricsCollector: CPUMetricsCollector {
    var mockResult: MonitoringResult<CPUReading> = .success(CPUReading(
        timestamp: Date(),
        usagePercentage: 45.0,
        userTicks: 100,
        systemTicks: 50
    ))
    
    func collect() -> MonitoringResult<CPUReading> {
        return mockResult
    }
}

final class MockProcessMetricsCollector: ProcessMetricsCollector {
    var mockProcesses: [ProcessInfo] = [
        ProcessInfo(
            pid: 1,
            cpuUsage: 5.0,
            memoryUsage: 2.0,
            command: "launchd",
            threadCount: 3,
            state: .running,
            parentPid: nil,
            startTime: Date().addingTimeInterval(-3600)
        ),
        ProcessInfo(
            pid: 123,
            cpuUsage: 75.0,
            memoryUsage: 25.0,
            command: "heavy_process",
            threadCount: 8,
            state: .running,
            parentPid: 1,
            startTime: Date().addingTimeInterval(-1800)
        ),
        ProcessInfo(
            pid: 456,
            cpuUsage: 0.0,
            memoryUsage: 0.0,
            command: "zombie_process",
            threadCount: 1,
            state: .zombie,
            parentPid: 1,
            startTime: Date().addingTimeInterval(-900)
        )
    ]
    
    func collectTopProcesses(limit: Int) -> MonitoringResult<[ProcessInfo]> {
        return .success(Array(mockProcesses.prefix(limit)))
    }
    
    func collectAllProcesses() -> MonitoringResult<[ProcessInfo]> {
        return .success(mockProcesses)
    }
}
