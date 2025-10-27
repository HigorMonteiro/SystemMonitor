import Foundation

// MARK: - Test Helpers

/// Mock Timer para testes síncronos
final class MockTimer {
    var callbacks: [(Date) -> Void] = []
    
    func fire() {
        callbacks.forEach { $0(Date()) }
    }
}

// MARK: - Domain Model Tests

func testCPUReadingHighUsage() {
    // Given
    let reading = CPUReading(
        timestamp: Date(),
        usagePercentage: 75.0,
        userTicks: 100,
        systemTicks: 50
    )
    
    // Then
    assert(reading.isHighUsage == true, "CPU usage above 70% should be marked as high")
    print("✅ testCPUReadingHighUsage passed")
}

func testCPUReadingNormalUsage() {
    // Given
    let reading = CPUReading(
        timestamp: Date(),
        usagePercentage: 45.0,
        userTicks: 100,
        systemTicks: 50
    )
    
    // Then
    assert(reading.isHighUsage == false, "CPU usage below 70% should not be marked as high")
    print("✅ testCPUReadingNormalUsage passed")
}

func testProcessInfoResourceIntensive() {
    // Given
    let process = ProcessInfo(
        pid: 1234,
        cpuUsage: 55.0,
        memoryUsage: 15.0,
        command: "Chrome"
    )
    
    // Then
    assert(process.isResourceIntensive == true, "Process with CPU > 50% should be resource intensive")
    print("✅ testProcessInfoResourceIntensive passed")
}

func testSystemSnapshotSummary() {
    // Given
    let cpuReading = CPUReading(timestamp: Date(), usagePercentage: 45.0, userTicks: 100, systemTicks: 50)
    let processes = [
        ProcessInfo(pid: 1, cpuUsage: 30.0, memoryUsage: 10.0, command: "Safari"),
        ProcessInfo(pid: 2, cpuUsage: 20.0, memoryUsage: 5.0, command: "Terminal")
    ]
    let snapshot = SystemSnapshot(
        timestamp: Date(),
        cpuReading: cpuReading,
        topProcesses: processes,
        totalProcesses: 100
    )
    
    // Then
    assert(snapshot.summary.contains("45.0%"), "Summary should contain CPU percentage")
    assert(snapshot.summary.contains("✅"), "Normal CPU should show green checkmark")
    print("✅ testSystemSnapshotSummary passed")
}

// MARK: - Service Tests

func testSystemMonitoringServiceCollectsSnapshot() {
    // Given
    let mockCPU = MockCPUMetricsCollector()
    mockCPU.mockResult = .success(CPUReading(
        timestamp: Date(),
        usagePercentage: 35.0,
        userTicks: 100,
        systemTicks: 50
    ))
    
    let mockProcess = MockProcessMetricsCollector()
    mockProcess.mockProcesses = [
        ProcessInfo(pid: 1, cpuUsage: 40.0, memoryUsage: 10.0, command: "Chrome"),
        ProcessInfo(pid: 2, cpuUsage: 25.0, memoryUsage: 8.0, command: "Safari")
    ]
    
    let service = SystemMonitoringService(
        cpuCollector: mockCPU,
        processCollector: mockProcess,
        topProcessLimit: 10
    )
    
    // When
    let result = service.collectSnapshot()
    
    // Then
    switch result {
    case .success(let snapshot):
        assert(snapshot.cpuReading.usagePercentage == 35.0, "Should return correct CPU usage")
        assert(snapshot.topProcesses.count == 2, "Should return all processes")
        assert(snapshot.topProcesses[0].command == "Chrome", "Should sort by CPU usage")
        print("✅ testSystemMonitoringServiceCollectsSnapshot passed")
        
    case .failure(let error):
        assertionFailure("Should not fail: \(error)")
    }
}

func testSystemMonitoringServiceIdentifiesResourceHogs() {
    // Given
    let mockCPU = MockCPUMetricsCollector()
    let mockProcess = MockProcessMetricsCollector()
    mockProcess.mockProcesses = [
        ProcessInfo(pid: 1, cpuUsage: 60.0, memoryUsage: 10.0, command: "Chrome"),    // HOG
        ProcessInfo(pid: 2, cpuUsage: 25.0, memoryUsage: 8.0, command: "Safari"),     // Normal
        ProcessInfo(pid: 3, cpuUsage: 5.0, memoryUsage: 25.0, command: "Docker"),     // HOG (memory)
        ProcessInfo(pid: 4, cpuUsage: 10.0, memoryUsage: 5.0, command: "Terminal")    // Normal
    ]
    
    let service = SystemMonitoringService(
        cpuCollector: mockCPU,
        processCollector: mockProcess
    )
    
    // When
    let result = service.identifyResourceHogs()
    
    // Then
    switch result {
    case .success(let hogs):
        assert(hogs.count == 2, "Should identify 2 resource hogs")
        assert(hogs[0].command == "Chrome", "Should sort by CPU usage")
        assert(hogs[1].command == "Docker", "Should include memory hogs")
        print("✅ testSystemMonitoringServiceIdentifiesResourceHogs passed")
        
    case .failure(let error):
        assertionFailure("Should not fail: \(error)")
    }
}

// MARK: - Presentation Tests

func testConsolePresenterFormatsSnapshot() {
    // Given
    let presenter = ConsoleSnapshotPresenter(showDetailedProcesses: true)
    let cpuReading = CPUReading(timestamp: Date(), usagePercentage: 42.5, userTicks: 100, systemTicks: 50)
    let processes = [
        ProcessInfo(pid: 1234, cpuUsage: 30.5, memoryUsage: 12.3, command: "Safari")
    ]
    let snapshot = SystemSnapshot(
        timestamp: Date(),
        cpuReading: cpuReading,
        topProcesses: processes,
        totalProcesses: 50
    )
    
    // When
    let output = presenter.present(snapshot)
    
    // Then
    assert(output.contains("42.5%"), "Should display CPU percentage")
    assert(output.contains("Safari"), "Should display process name")
    assert(output.contains("1234"), "Should display PID")
    print("✅ testConsolePresenterFormatsSnapshot passed")
}

func testMinimalPresenterFormatsSnapshot() {
    // Given
    let presenter = MinimalSnapshotPresenter()
    let cpuReading = CPUReading(timestamp: Date(), usagePercentage: 42.5, userTicks: 100, systemTicks: 50)
    let processes = [
        ProcessInfo(pid: 1234, cpuUsage: 30.5, memoryUsage: 12.3, command: "Safari")
    ]
    let snapshot = SystemSnapshot(
        timestamp: Date(),
        cpuReading: cpuReading,
        topProcesses: processes,
        totalProcesses: 50
    )
    
    // When
    let output = presenter.present(snapshot)
    
    // Then
    assert(output.contains("42.5%"), "Should display CPU percentage")
    assert(output.contains("Safari"), "Should display top process")
    print("✅ testMinimalPresenterFormatsSnapshot passed")
}

// MARK: - Test Runner

func runAllTests() {
    print("""
    
    ╔═══════════════════════════════════════════════════════════════════╗
    ║  🧪 Running Unit Tests                                            ║
    ╚═══════════════════════════════════════════════════════════════════╝
    
    """)
    
    print("📦 Domain Model Tests:")
    testCPUReadingHighUsage()
    testCPUReadingNormalUsage()
    testProcessInfoResourceIntensive()
    testSystemSnapshotSummary()
    
    print("\n📦 Service Tests:")
    testSystemMonitoringServiceCollectsSnapshot()
    testSystemMonitoringServiceIdentifiesResourceHogs()
    
    print("\n📦 Presentation Tests:")
    testConsolePresenterFormatsSnapshot()
    testMinimalPresenterFormatsSnapshot()
    
    print("""
    
    ╔═══════════════════════════════════════════════════════════════════╗
    ║  ✅ All tests passed!                                             ║
    ╚═══════════════════════════════════════════════════════════════════╝
    
    """)
}

// Descomente para rodar os testes
// runAllTests()
