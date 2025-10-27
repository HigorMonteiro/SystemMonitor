import Foundation

// MARK: - Presentation Layer

/// Formata snapshots do sistema para exibição
protocol SnapshotPresenter {
    func present(_ snapshot: SystemSnapshot) -> String
}

/// Apresentador padrão com formatação colorida
final class ConsoleSnapshotPresenter: SnapshotPresenter {
    private let showDetailedProcesses: Bool
    private var readingCounter: Int = 0
    
    init(showDetailedProcesses: Bool = true) {
        self.showDetailedProcesses = showDetailedProcesses
    }
    
    func present(_ snapshot: SystemSnapshot) -> String {
        readingCounter += 1
        
        var output = """
        
        ╔════════════════════════════════════════════════════════════════╗
        ║  📊 SYSTEM MONITOR - Leitura #\(readingCounter)
        ║  🕐 \(formatTimestamp(snapshot.timestamp))
        ╚════════════════════════════════════════════════════════════════╝
        
        """
        
        // CPU Info
        output += formatCPUSection(snapshot.cpuReading)
        output += "\n"
        
        // Process Info
        if showDetailedProcesses {
            output += formatProcessSection(snapshot.topProcesses, total: snapshot.totalProcesses)
            // output += formatProcessIssues(snapshot) // Temporarily disabled
        } else {
            output += formatProcessSummary(snapshot.topProcesses)
        }
        
        return output
    }
    
    private func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
    
    private func formatCPUSection(_ reading: CPUReading) -> String {
        let indicator = cpuIndicator(reading.usagePercentage)
        let bar = progressBar(reading.usagePercentage, width: 30)
        
        return """
        🔥 CPU USAGE: \(String(format: "%.1f%%", reading.usagePercentage)) \(indicator)
        \(bar)
        
        📈 Details:
           User:   \(String(format: "%.0f", reading.userTicks)) ticks
           System: \(String(format: "%.0f", reading.systemTicks)) ticks
        """
    }
    
    private func formatProcessSection(_ processes: [ProcessInfo], total: Int) -> String {
        var output = """
        
        🔍 TOP PROCESSES (showing \(processes.count) of \(total)):
        ┌──────┬────────┬────────┬─────────────────────────────────────┐
        │  PID │  %CPU  │  %MEM  │  COMMAND                            │
        ├──────┼────────┼────────┼─────────────────────────────────────┤
        
        """
        
        for process in processes {
            let alert = process.isResourceIntensive ? "⚠️ " : "   "
            let command = truncate(process.command, maxLength: 35)
            
            output += String(format: "│%s%5d │ %5.1f%% │ %5.1f%% │ %-35s │\n",
                           alert,
                           process.pid,
                           process.cpuUsage,
                           process.memoryUsage,
                           command)
        }
        
        output += "└──────┴────────┴────────┴─────────────────────────────────────┘"
        
        return output
    }
    
    private func formatProcessIssues(_ snapshot: SystemSnapshot) -> String {
        var output = ""
        
        if !snapshot.zombieProcesses.isEmpty || !snapshot.orphanProcesses.isEmpty {
            output += "\n\n⚠️  PROCESS ISSUES:\n"
            
            if !snapshot.zombieProcesses.isEmpty {
                output += "   🧟 Zombie Processes (\(snapshot.zombieProcesses.count)):\n"
                for zombie in snapshot.zombieProcesses.prefix(3) {
                    output += "      • \(zombie.command) (PID: \(zombie.pid))\n"
                }
            }
            
            if !snapshot.orphanProcesses.isEmpty {
                output += "   👶 Orphan Processes (\(snapshot.orphanProcesses.count)):\n"
                for orphan in snapshot.orphanProcesses.prefix(3) {
                    output += "      • \(orphan.command) (PID: \(orphan.pid))\n"
                }
            }
        }
        
        if !snapshot.criticalProcesses.isEmpty {
            output += "\n\n🔒 CRITICAL PROCESSES:\n"
            for critical in snapshot.criticalProcesses.prefix(5) {
                let status = critical.isResourceIntensive ? "⚠️" : "✅"
                output += "   \(status) \(critical.command) (PID: \(critical.pid)) - CPU: \(String(format: "%.1f%%", critical.cpuUsage))\n"
            }
        }
        
        return output
    }
    
    private func formatProcessSummary(_ processes: [ProcessInfo]) -> String {
        let heavyProcesses = processes.filter { $0.isResourceIntensive }
        
        return """
        
        📊 PROCESS SUMMARY:
           Total monitored: \(processes.count)
           Resource intensive: \(heavyProcesses.count)
        """
    }
    
    // MARK: - Helper Functions
    
    private func cpuIndicator(_ usage: Double) -> String {
        switch usage {
        case 0..<30:
            return "✅ Low"
        case 30..<60:
            return "⚡️ Medium"
        case 60..<80:
            return "⚠️  High"
        default:
            return "🔴 Critical"
        }
    }
    
    private func progressBar(_ percentage: Double, width: Int) -> String {
        let filled = Int((percentage / 100.0) * Double(width))
        let empty = width - filled
        
        let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: empty)
        return "[\(bar)]"
    }
    
    
    private func truncate(_ text: String, maxLength: Int) -> String {
        if text.count <= maxLength {
            return text
        }
        let endIndex = text.index(text.startIndex, offsetBy: maxLength - 3)
        return String(text[..<endIndex]) + "..."
    }
}

/// Apresentador minimalista para logs rápidos
final class MinimalSnapshotPresenter: SnapshotPresenter {
    func present(_ snapshot: SystemSnapshot) -> String {
        let time = snapshot.timestamp.formatted(date: .omitted, time: .shortened)
        let cpu = String(format: "%.1f%%", snapshot.cpuReading.usagePercentage)
        let topProcess = snapshot.topProcesses.first?.command ?? "N/A"
        
        return "\(time) | CPU: \(cpu) | Top: \(topProcess)"
    }
}

/// Apresentador para análise de tendências de processos
final class ProcessTrendPresenter {
    func presentTrends(_ trends: [ProcessTrend]) -> String {
        guard !trends.isEmpty else {
            return "📊 No trend data available"
        }
        
        var output = """
        
        📈 PROCESS TREND ANALYSIS
        ════════════════════════════════════════════════════════════════════
        
        """
        
        let concerningTrends = trends.filter { $0.needsAttention }
        let stableTrends = trends.filter { !$0.needsAttention }
        
        if !concerningTrends.isEmpty {
            output += "⚠️  CONCERNING TRENDS (\(concerningTrends.count)):\n"
            for trend in concerningTrends.prefix(5) {
                let issues = [trend.isGrowingMemory ? "Memory Growing" : nil,
                             trend.isSpikingCpu ? "CPU Spiking" : nil,
                             trend.trendDirection == .increasing ? "Increasing" : nil]
                    .compactMap { $0 }
                    .joined(separator: ", ")
                
                output += String(format: "   • %s %s (PID: %d)\n", 
                               trend.trendDirection.emoji,
                               trend.command,
                               trend.pid)
                output += String(format: "     CPU: %.1f%% avg | Memory: %.1f%% avg | Issues: %s\n",
                               trend.averageCpuUsage,
                               trend.averageMemoryUsage,
                               issues)
            }
            output += "\n"
        }
        
        if !stableTrends.isEmpty {
            output += "✅ STABLE PROCESSES (\(stableTrends.count)):\n"
            for trend in stableTrends.prefix(3) {
                output += String(format: "   • %s %s (PID: %d) - CPU: %.1f%% avg\n",
                               trend.trendDirection.emoji,
                               trend.command,
                               trend.pid,
                               trend.averageCpuUsage)
            }
        }
        
        return output
    }
    
    func presentProcessAnalysis(_ analysis: ProcessAnalysis) -> String {
        var output = """
        
        🔍 PROCESS ANALYSIS REPORT
        ════════════════════════════════════════════════════════════════════
        
        """
        
        if analysis.hasIssues {
            output += "⚠️  ISSUES DETECTED:\n\n"
            
            if !analysis.zombieProcesses.isEmpty {
                output += "🧟 Zombie Processes (\(analysis.zombieProcesses.count)):\n"
                for zombie in analysis.zombieProcesses.prefix(5) {
                    output += "   • \(zombie.command) (PID: \(zombie.pid))\n"
                }
                output += "\n"
            }
            
            if !analysis.orphanProcesses.isEmpty {
                output += "👶 Orphan Processes (\(analysis.orphanProcesses.count)):\n"
                for orphan in analysis.orphanProcesses.prefix(5) {
                    output += "   • \(orphan.command) (PID: \(orphan.pid))\n"
                }
                output += "\n"
            }
            
            if !analysis.highThreadCountProcesses.isEmpty {
                output += "🧵 High Thread Count Processes (\(analysis.highThreadCountProcesses.count)):\n"
                for process in analysis.highThreadCountProcesses.prefix(5) {
                    output += "   • \(process.command) (PID: \(process.pid)) - \(process.threadCount) threads\n"
                }
                output += "\n"
            }
        } else {
            output += "✅ No critical issues detected\n\n"
        }
        
        output += "📊 SUMMARY:\n"
        output += "   Total Processes: \(analysis.totalProcesses)\n"
        output += "   Long Running (>1h): \(analysis.longRunningProcesses.count)\n"
        output += "   Issues Found: \(analysis.zombieProcesses.count + analysis.orphanProcesses.count + analysis.highThreadCountProcesses.count)\n"
        
        return output
    }
}
