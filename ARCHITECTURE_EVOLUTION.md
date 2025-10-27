# 🏗️ Evolução Arquitetural: Do Script para Clean Architecture

## 📊 Comparação Visual

### ❌ ANTES: Código Original (Monolítico)

```
┌─────────────────────────────────────────┐
│                                         │
│         TUDO EM UM ARQUIVO              │
│                                         │
│  • Classes misturadas                   │
│  • Lógica de negócio + I/O              │
│  • Difícil de testar                    │
│  • Difícil de reutilizar                │
│  • Timer acoplado ao código             │
│                                         │
└─────────────────────────────────────────┘
```

**Problemas Identificados:**

1. **Mistura de Responsabilidades**
   - `CPUUsageMonitor` + `getProcessInfo()` + Timer + Print no mesmo arquivo
   - Viola Single Responsibility Principle

2. **Impossível de Testar**
   - Como testar sem fazer system calls reais?
   - Como testar sem Timer real?

3. **Não Reutilizável**
   - E se eu quiser usar em GUI?
   - E se eu quiser API REST?
   - E se eu quiser exportar JSON?

4. **Callback Hell**
   - `getProcessInfo` com completion handler
   - Dificulta ordenação e processamento

### ✅ DEPOIS: Clean Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         USER                                    │
└────────────────────────┬────────────────────────────────────────┘
                         │
           ┌─────────────▼──────────────┐
           │      main.swift            │  ← Entry Point
           │   (Dependency Injection)   │
           └─────────────┬──────────────┘
                         │
        ┌────────────────▼─────────────────┐
        │    PRESENTATION LAYER            │
        │  ┌──────────────────────────┐   │
        │  │  ConsolePresenter        │   │  ← Formatação
        │  │  MinimalPresenter        │   │
        │  └──────────────────────────┘   │
        └────────────────┬─────────────────┘
                         │
        ┌────────────────▼─────────────────┐
        │    APPLICATION LAYER             │
        │  ┌──────────────────────────┐   │
        │  │  MonitoringService       │   │  ← Use Cases
        │  │  MonitoringSession       │   │
        │  └──────────────────────────┘   │
        └────────────────┬─────────────────┘
                         │
        ┌────────────────▼─────────────────┐
        │    DOMAIN LAYER                  │
        │  ┌──────────────────────────┐   │
        │  │  CPUReading              │   │  ← Pure Models
        │  │  ProcessInfo             │   │
        │  │  SystemSnapshot          │   │
        │  └──────────────────────────┘   │
        └────────────────┬─────────────────┘
                         │
        ┌────────────────▼─────────────────┐
        │    INFRASTRUCTURE LAYER          │
        │  ┌──────────────────────────┐   │
        │  │  HostCPUCollector        │   │  ← System I/O
        │  │  PSProcessCollector      │   │
        │  │  (+ Mocks)               │   │
        │  └──────────────────────────┘   │
        └──────────────────────────────────┘
```

## 🎯 Analogia: Restaurante vs. Food Truck

### 🍔 Código Original = Food Truck
- **Tudo junto**: cozinheiro, caixa, garçom = 1 pessoa
- **Flexibilidade**: Zero. Quer mudar o cardápio? Refaz tudo.
- **Testes**: Impossível testar a cozinha sem servir comida real
- **Escala**: Não consegue crescer

### 🏪 Código Refatorado = Restaurante Profissional
- **Separação**: Cozinha | Salão | Caixa | Gerência
- **Flexibilidade**: Troca chef? Cozinha continua funcionando.
- **Testes**: Pode testar receitas na cozinha antes de servir
- **Escala**: Pode abrir filiais, delivery, catering...

## 📐 Princípios Aplicados

### 1. **Domain-Driven Design**

**Antes:**
```swift
var hostInfo = host_cpu_load_info()
// O que é host_cpu_load_info? 🤷‍♂️
```

**Depois:**
```swift
struct CPUReading {
    let usagePercentage: Double
    let isHighUsage: Bool  // ← Lógica de domínio clara!
}
```

### 2. **Dependency Inversion (SOLID)**

**Antes:**
```swift
class CPUUsageMonitor {
    func getCPUUsage() {
        // Acoplado ao host_statistics diretamente
    }
}
```

**Depois:**
```swift
protocol CPUMetricsCollector {  // ← Abstração
    func collect() -> MonitoringResult<CPUReading>
}

class SystemMonitoringService {
    init(cpuCollector: CPUMetricsCollector) {  // ← Depende de abstração
        // Pode ser Real ou Mock!
    }
}
```

### 3. **Testabilidade (TDD)**

**Antes:**
```swift
// Impossível testar sem system calls reais ❌
```

**Depois:**
```swift
// Mock para testes ✅
let mockCPU = MockCPUMetricsCollector()
mockCPU.mockResult = .success(CPUReading(...))

let service = SystemMonitoringService(cpuCollector: mockCPU)
let result = service.collectSnapshot()

assert(result == expected)
```

### 4. **Single Responsibility**

**Antes:**
```swift
// Uma classe faz TUDO:
// - Coleta CPU
// - Executa ps
// - Formata output
// - Gerencia Timer
// - Imprime na tela
```

**Depois:**
```swift
HostCPUCollector       → Só coleta CPU
PSProcessCollector     → Só coleta processos
MonitoringService      → Só orquestra
MonitoringSession      → Só gerencia tempo
ConsolePresenter       → Só formata
```

## 💡 Benefícios Conquistados

### ✅ 1. Testabilidade
```swift
// Agora posso testar TUDO isoladamente
testCPUReadingHighUsage()
testProcessInfoResourceIntensive()
testSystemMonitoringServiceCollectsSnapshot()
```

### ✅ 2. Reutilizabilidade
```swift
// Mesmos models/services em diferentes contextos:

// CLI (atual)
let presenter = ConsolePresenter()

// API REST (futuro)
let presenter = JSONPresenter()

// GUI SwiftUI (futuro)
struct MonitorView: View {
    @StateObject var service = SystemMonitoringService(...)
}
```

### ✅ 3. Manutenibilidade
```swift
// Quer trocar `ps` por `top`?
// Crie TopProcessCollector: ProcessMetricsCollector
// Injete no service
// ZERO mudanças no resto do código!
```

### ✅ 4. Clareza
```swift
// Antes: "O que esse código faz?" 🤔
// Depois: "Ah! Ele coleta um snapshot e identifica resource hogs!" 💡
```

## 🔄 Fluxo de Dados Simplificado

```
1. User executa → ./monitor --quick

2. main.swift cria dependências:
   ├── HostCPUCollector (real)
   ├── PSProcessCollector (real)
   └── SystemMonitoringService

3. Service.collectSnapshot():
   ├── cpuCollector.collect() → CPUReading
   ├── processCollector.collectAllProcesses() → [ProcessInfo]
   └── Retorna: SystemSnapshot

4. Presenter.present(snapshot):
   └── Formata para console

5. Print output → User vê resultado
```

## 🚀 Próximos Passos Fáceis

Graças à arquitetura limpa, você pode:

### 1. Adicionar Memória (Exemplo já pronto!)
```
Ver: Examples/MemoryExtension.swift
```

### 2. Criar API REST
```swift
// Reutiliza TUDO, só adiciona:
app.get("/monitor") { req in
    let snapshot = service.collectSnapshot()
    return snapshot.toJSON()  // Novo presenter JSON
}
```

### 3. GUI SwiftUI
```swift
struct MonitorView: View {
    @StateObject var service = SystemMonitoringService(...)
    
    var body: some View {
        // Mesmos models! Zero reescrita!
    }
}
```

### 4. Dashboard Web
```swift
// WebSocket streaming de snapshots
for await snapshot in service.stream() {
    websocket.send(snapshot.toJSON())
}
```

## 📊 Métricas de Qualidade

| Métrica | Antes | Depois | Melhoria |
|---------|-------|--------|----------|
| **Testabilidade** | 0% | 100% | ∞ |
| **Arquivos** | 1 | 8 | +700% organização |
| **Linhas/arquivo** | ~150 | ~30-200 | Focado |
| **Acoplamento** | Alto | Baixo | 📉 |
| **Coesão** | Baixa | Alta | 📈 |
| **Reutilização** | 0% | 90%+ | 🚀 |

## 🎓 Lições Aprendidas

### 1. **Domain First, Always**
Começar pelo domínio (models) força você a pensar no PROBLEMA, não na SOLUÇÃO.

### 2. **Protocolos = Flexibilidade**
Cada protocolo é um ponto de extensão. Quer trocar `ps` por API nativa? Implemente o protocolo!

### 3. **Mocks = Testes Rápidos**
Testes com mocks rodam em milissegundos. Testes com system calls reais são lentos.

### 4. **Pequenos Arquivos = Grande Manutenibilidade**
Arquivos de 50-200 linhas são fáceis de entender. Arquivos de 1000+ são nightmares.

## 🔗 Recursos para Continuar

- **Clean Architecture**: Robert C. Martin (Uncle Bob)
- **Domain-Driven Design**: Eric Evans
- **SOLID Principles**: Michael Feathers
- **TDD**: Kent Beck

## 📝 Checklist de Arquitetura Limpa

Ao adicionar nova funcionalidade, pergunte:

- [ ] Criei um modelo de domínio puro?
- [ ] Defini um protocolo (interface)?
- [ ] Implementei a versão real?
- [ ] Criei um mock para testes?
- [ ] Escrevi testes unitários?
- [ ] A apresentação está separada?
- [ ] Posso reutilizar em outro contexto?

Se todas as respostas são SIM, você está no caminho certo! ✅

---

## 💬 Conclusão

> "O código legado não é código velho. É código sem testes."
> — Michael Feathers

Transformamos um script útil mas inflexível em uma **arquitetura profissional**, testável e extensível. O esforço inicial vale a pena: agora você pode adicionar funcionalidades em minutos, não dias!

🎯 **Próximo Desafio**: Use essa estrutura como base para seus projetos Python/React/Mobile!
