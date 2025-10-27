# 🚀 Quick Start Guide

## Início Rápido (3 passos)

```bash
# 1. Entre no diretório
cd SystemMonitor

# 2. Compile
./build.sh

# 3. Execute
./monitor
```

## 📋 Comandos Essenciais

### Build & Run
```bash
./build.sh              # Compila
./build.sh run          # Compila + executa
./build.sh clean        # Limpa builds anteriores
./build.sh test         # Roda testes
```

### Modos de Uso
```bash
# ⚡ Quick Check - Snapshot único
./monitor --quick

# 📊 Monitoramento Contínuo (padrão: 10 leituras x 2s)
./monitor

# ⏱️ Customizado
./monitor --readings 30 --interval 1    # 30 leituras x 1s
./monitor --readings 100 --interval 5   # 100 leituras x 5s
```

### Casos de Uso Reais

#### 1. Mac está lento agora
```bash
./monitor --quick
# Identifica imediatamente qual processo está consumindo recursos
```

#### 2. Renderizando vídeo/compilando código
```bash
./monitor --readings 60 --interval 5
# Monitora por 5 minutos para ver padrões
```

#### 3. Debugging de problema intermitente
```bash
./monitor --readings 300 > performance.log
# Coleta 10 minutos de dados (300 x 2s)
# Analise depois no arquivo
```

#### 4. Benchmark antes/depois de otimização
```bash
# Antes
./monitor --readings 20 > before.log

# [Faça suas otimizações]

# Depois
./monitor --readings 20 > after.log

# Compare
diff before.log after.log
```

## 🎯 Interpretando os Resultados

### Indicadores de CPU
- `✅ Low` (0-30%) → Tudo normal
- `⚡️ Medium` (30-60%) → Uso moderado, OK
- `⚠️  High` (60-80%) → Atenção! Sistema trabalhando pesado
- `🔴 Critical` (80%+) → Crítico! Feche aplicações

### Processos Marcados com ⚠️
- CPU > 50% OU
- Memória > 20%

São candidatos a serem fechados se seu Mac estiver lento.

## 🔧 Troubleshooting

### "Permission denied"
```bash
chmod +x build.sh
./build.sh
```

### "Command not found: swiftc"
Você precisa do Xcode Command Line Tools:
```bash
xcode-select --install
```

### Build falha
```bash
# Limpe e tente novamente
./build.sh clean
./build.sh
```

## 💡 Dicas Pro

### 1. Alias para acesso rápido
Adicione no seu `~/.zshrc` ou `~/.bashrc`:
```bash
alias monitor='~/SystemMonitor/monitor'
alias monitor-quick='~/SystemMonitor/monitor --quick'
```

### 2. Monitoramento em Background
```bash
./monitor --readings 1000 > ~/Desktop/performance_$(date +%Y%m%d_%H%M%S).log &
# Roda em background, salva log na área de trabalho
```

### 3. Watch específico
```bash
# Monitore enquanto roda outro comando
./monitor --readings 50 &
MONITOR_PID=$!
# [seu comando pesado aqui]
wait $MONITOR_PID
```

## 📊 Comparação com Ferramentas Nativas

| Ferramenta | Vantagem | Desvantagem |
|------------|----------|-------------|
| **Activity Monitor** | Interface gráfica | Consome recursos |
| **top** | Leve | Interface ruim |
| **htop** | Bonito | Precisa instalar |
| **Este Monitor** | Leve + Customizável + Logs | CLI only |

## 🎨 Customizações Futuras

Edite os arquivos para adicionar:

1. **Alertas de Email** → `Application/MonitoringService.swift`
2. **Limite de Temperatura** → `Domain/Models.swift`
3. **Export JSON** → `Presentation/Presenters.swift`
4. **GUI SwiftUI** → Crie novo projeto importando os models

## 📚 Arquitetura em 30 segundos

```
User
  ↓
main.swift (orchestration)
  ↓
Application/MonitoringService (use cases)
  ↓
Infrastructure/Collectors (system calls)
  ↓
Domain/Models (pure data)
  ↓
Presentation/Presenters (formatting)
  ↓
User vê o output
```

**Benefício**: Cada camada é testável e substituível independentemente!

---

🎯 **Pro Tip**: Execute `./monitor --quick` sempre que seu Mac ficar lento para identificar o culpado em segundos!
