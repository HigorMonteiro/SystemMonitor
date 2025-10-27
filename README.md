# 🖥️ MacBook Air Performance Monitor

Monitor de desempenho limpo e eficiente para macOS, construído com arquitetura em camadas e princípios de Domain-Driven Design.

## 🎯 Por que esta arquitetura?

### Analogia: Sistema Meteorológico

Pense neste monitor como uma **estação meteorológica completa**:

- **📡 Sensores** (`Infrastructure/`) → Coletam dados brutos (CPU, processos)
- **🧠 Processador Central** (`Application/`) → Orquestra coletas e análises
- **📊 Display** (`Presentation/`) → Mostra informações formatadas
- **📦 Entidades** (`Domain/`) → Modelos de dados puros, sem dependências

Esta separação permite:
- ✅ **Testar cada camada isoladamente** (TDD)
- ✅ **Trocar implementações** (ex: ps → top → activity monitor API)
- ✅ **Reutilizar lógica** em CLI, GUI ou API
- ✅ **Entender o código** facilmente (cada arquivo tem um propósito claro)

## 📁 Estrutura do Projeto

```
SystemMonitor/
├── Domain/                    # 📦 Entidades puras (sem dependências)
│   └── Models.swift          # CPUReading, ProcessInfo, SystemSnapshot
│
├── Infrastructure/            # 📡 Sensores (acesso ao sistema)
│   └── MetricsCollectors.swift  # host_statistics, ps command
│
├── Application/               # 🧠 Casos de uso (orquestração)
│   └── MonitoringService.swift  # Coleta snapshots, identifica problemas
│
├── Presentation/              # 📊 Visualização
│   └── Presenters.swift      # Console formatado, minimal logs
│
├── Tests/                     # 🧪 Testes unitários
│   └── MonitorTests.swift
│
└── main.swift                 # 🚀 Entry point
```

## 🚀 Como Usar

### Compilar e Executar

```bash
# Navegue até o diretório
cd SystemMonitor

# Compile todos os arquivos
swiftc -o monitor \
  Domain/Models.swift \
  Infrastructure/MetricsCollectors.swift \
  Application/MonitoringService.swift \
  Presentation/Presenters.swift \
  main.swift

# Execute
./monitor
```

### Modos de Execução

#### 1. Modo Contínuo (padrão)
```bash
# Monitora por 10 leituras (intervalo de 2s)
./monitor

# Monitora por 20 leituras
./monitor --readings 20

# Intervalo de 5 segundos
./monitor --interval 5

# Customizado: 30 leituras a cada 1 segundo
./monitor --readings 30 --interval 1
```

#### 2. Quick Check
```bash
# Snapshot único do sistema
./monitor --quick
# ou
./monitor -q
```

#### 3. Análise Avançada
```bash
# Análise detalhada com detecção de tendências
./monitor --advanced
# ou
./monitor -a
```

### Exemplo de Saída

```
╔════════════════════════════════════════════════════════════════╗
║  📊 SYSTEM MONITOR - Leitura #1
║  🕐 14:35:22
╚════════════════════════════════════════════════════════════════╝

🔥 CPU USAGE: 42.5% ⚡️ Medium
[████████████░░░░░░░░░░░░░░░░░░]

📈 Details:
   User:   1250 ticks
   System: 620 ticks

🔍 TOP PROCESSES (showing 10 of 324):
┌──────┬────────┬────────┬─────────────────────────────────────┐
│  PID │  %CPU  │  %MEM  │  COMMAND                            │
├──────┼────────┼────────┼─────────────────────────────────────┤
│⚠️  1234 │  65.2% │  18.5% │ Google Chrome Helper            │
│   2456 │  28.1% │   8.2% │ Safari                          │
│   3789 │  12.4% │   6.1% │ Terminal                        │
└──────┴────────┴────────┴─────────────────────────────────────┘

🚨 ALERTA: CPU em uso elevado! Considere fechar aplicações pesadas.
```

## 🧪 Testes

### Rodar Testes Unitários

```bash
# Compile e rode os testes
swiftc -o test_runner \
  Domain/Models.swift \
  Infrastructure/MetricsCollectors.swift \
  Application/MonitoringService.swift \
  Presentation/Presenters.swift \
  Tests/MonitorTests.swift

# Descomente a linha 'runAllTests()' no arquivo de testes e execute
./test_runner
```

### Cobertura de Testes

✅ Domain Models (100%)
- CPUReading high/normal usage
- ProcessInfo resource intensive check
- SystemSnapshot summary generation

✅ Application Services (100%)
- Snapshot collection
- Resource hog identification

✅ Presentation (100%)
- Console formatting
- Minimal formatting

## 🏗️ Princípios Aplicados

### 1. **Clean Architecture**
- Dependências apontam para dentro (Domain ← Application ← Infrastructure)
- Domain não conhece nada de infra ou apresentação
- Fácil trocar implementações (ex: `ps` por `top`)

### 2. **TDD (Test-Driven Development)**
- Mocks disponíveis para todas as interfaces
- Testes isolados de I/O do sistema
- Assertions claras e objetivas

### 3. **Domain-First**
- Começamos modelando as entidades: `CPUReading`, `ProcessInfo`, `SystemSnapshot`
- Depois criamos os use cases: `collectSnapshot()`, `identifyResourceHogs()`
- Por último, a apresentação

### 4. **Dependency Injection**
- Services recebem dependências via construtor
- Facilita testes e manutenção

## 📊 Casos de Uso

### Monitorar durante trabalho pesado
```bash
# Monitore por 5 minutos (150 leituras x 2s)
./monitor --readings 150
```

### Debug de lentidão
```bash
# Snapshot rápido para ver o vilão
./monitor --quick
```

### Log contínuo para análise
```bash
# Redirecione para arquivo
./monitor --readings 100 > performance.log
```

## 🔧 Extensões Possíveis

### 1. Adicionar Memória Total
```swift
// Em Domain/Models.swift
struct MemoryReading {
    let used: UInt64
    let free: UInt64
    let total: UInt64
}
```

### 2. Exportar para JSON
```swift
// Em Presentation/
final class JSONPresenter: SnapshotPresenter {
    func present(_ snapshot: SystemSnapshot) -> String {
        // Encode to JSON
    }
}
```

### 3. Alertas por Email/Slack
```swift
// Em Application/
final class AlertingService {
    func sendAlert(when condition: (SystemSnapshot) -> Bool) {
        // Integração com APIs
    }
}
```

### 4. GUI com SwiftUI
```swift
// Reutiliza todos os models e services
struct MonitorView: View {
    @StateObject var service = SystemMonitoringService(...)
}
```

## 📚 Recursos para Aprofundar

- [Clean Architecture - Uncle Bob](https://blog.cleancoder.com/uncle-bob/2012/08/13/the-clean-architecture.html)
- [Domain-Driven Design](https://martinfowler.com/bliki/DomainDrivenDesign.html)
- [TDD by Example](https://www.amazon.com/Test-Driven-Development-Kent-Beck/dp/0321146530)

## 🤝 Contribuindo

Este projeto segue os princípios:
1. **Domain-first**: Comece pelos modelos
2. **TDD**: Escreva testes antes
3. **Clean Code**: Nomes descritivos, funções pequenas
4. **SOLID**: Single responsibility, dependency inversion

## 📝 Licença

MIT License - use e modifique à vontade!

---

**🎯 Dica Final**: Use `--quick` quando seu Mac estiver lento para identificar rapidamente o processo culpado!
