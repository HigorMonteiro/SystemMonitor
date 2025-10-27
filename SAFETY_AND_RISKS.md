# ⚠️ Análise de Riscos e Mitigação

## 🔴 RISCOS IDENTIFICADOS

### 1. Loop Infinito no RunLoop
**RISCO CRÍTICO**: Sim, existe!

```swift
// PROBLEMA no código atual:
RunLoop.main.run()  // ← NUNCA TERMINA se não houver maxReadings!
```

**Cenário de Falha:**
```bash
# Se o usuário não passar maxReadings, o código roda PARA SEMPRE
./monitor  # ← Tem limite? Sim (10 leituras)
./monitor --readings 0  # ← PERIGO! Loop infinito!
```

**Impacto:**
- ❌ Processo fica em background consumindo recursos
- ❌ Usuário pode não perceber (sem indicador visual)
- ❌ Pode criar múltiplos processos se executar várias vezes

### 2. Permissões de Sistema
**RISCO MÉDIO**: Código usa APIs privilegiadas

```swift
host_statistics()  // Requer permissões do sistema
```

**Possíveis Problemas:**
- Em Macs com SIP ativo, pode falhar silenciosamente
- Em empresas com MDM, pode ser bloqueado
- Em futuras versões do macOS, pode precisar de entitlements

### 3. Vazamento de Memória no Timer
**RISCO BAIXO**: Timer não é invalidado corretamente

```swift
timer = Timer.scheduledTimer(...)  // Se falhar, timer fica ativo
```

### 4. Processo Órfão em Background
**RISCO MÉDIO**: Se terminal for fechado, processo continua

```bash
./monitor &  # ← Pode continuar rodando após fechar terminal
```

### 5. Race Condition no prevCpuInfo
**RISCO BAIXO**: Múltiplas leituras simultâneas

```swift
private var prevCpuInfo: host_cpu_load_info?  // Não thread-safe
```

---

## ✅ SOLUÇÕES E MITIGAÇÕES

### 1. Proteger contra Loop Infinito

```swift
// Adicionar timeout de segurança
final class SafeMonitoringSession {
    private let maxDuration: TimeInterval  // NEW!
    private var startTime: Date?
    
    init(
        service: SystemMonitoringService,
        interval: TimeInterval = 2.0,
        maxReadings: Int? = nil,
        maxDuration: TimeInterval = 600.0  // 10 min máximo
    ) {
        self.service = service
        self.interval = interval
        self.maxReadings = maxReadings
        self.maxDuration = maxDuration
    }
    
    func start() {
        startTime = Date()
        
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            // PROTEÇÃO: Timeout absoluto
            if let start = self.startTime,
               Date().timeIntervalSince(start) > self.maxDuration {
                print("⚠️  Timeout reached (\(self.maxDuration)s). Stopping monitor.")
                self.stop()
                return
            }
            
            self.performReading()
        }
    }
}
```

### 2. Validação de Argumentos

```swift
func parseArguments() -> (mode: String, readings: Int, interval: TimeInterval) {
    // ...
    
    // VALIDAÇÕES:
    if readings <= 0 {
        print("⚠️  Invalid --readings value. Using default: 10")
        readings = 10
    }
    
    if readings > 1000 {
        print("⚠️  Too many readings (\(readings)). Capped at 1000")
        readings = 1000
    }
    
    if interval < 0.1 {
        print("⚠️  Interval too short. Using 0.1s minimum")
        interval = 0.1
    }
    
    if interval > 60.0 {
        print("⚠️  Interval too long. Using 60s maximum")
        interval = 60.0
    }
    
    return (mode, readings, interval)
}
```

### 3. Garantir Limpeza de Recursos

```swift
// Signal handler para Ctrl+C
import Darwin

func setupSignalHandlers(session: MonitoringSession) {
    // Captura Ctrl+C (SIGINT)
    signal(SIGINT) { _ in
        print("\n\n⚠️  Interrupted! Cleaning up...")
        session.stop()
        exit(0)
    }
    
    // Captura SIGTERM
    signal(SIGTERM) { _ in
        print("\n\n⚠️  Terminated! Cleaning up...")
        session.stop()
        exit(0)
    }
}
```

### 4. PID File para Detectar Múltiplas Instâncias

```swift
import Foundation

class ProcessLock {
    private let pidFilePath = "/tmp/system_monitor.pid"
    
    func acquire() -> Bool {
        // Verifica se já existe instância rodando
        if FileManager.default.fileExists(atPath: pidFilePath) {
            if let pidString = try? String(contentsOfFile: pidFilePath),
               let pid = Int32(pidString.trimmingCharacters(in: .whitespacesAndNewlines)) {
                
                // Verifica se processo ainda está vivo
                if kill(pid, 0) == 0 {
                    print("⚠️  Another instance is already running (PID: \(pid))")
                    return false
                } else {
                    // Processo morto, remove PID file antigo
                    try? FileManager.default.removeItem(atPath: pidFilePath)
                }
            }
        }
        
        // Cria novo PID file
        let pid = getpid()
        try? "\(pid)".write(toFile: pidFilePath, atomically: true, encoding: .utf8)
        return true
    }
    
    func release() {
        try? FileManager.default.removeItem(atPath: pidFilePath)
    }
}
```

---

## 🔧 INTEGRAÇÃO COM TERMINAL/NEOVIM/MENU

### 1. Comandos Rápidos do Terminal

**~/.zshrc ou ~/.bashrc:**
```bash
# Aliases
alias monitor-quick='~/SystemMonitor/monitor --quick'
alias monitor-5min='~/SystemMonitor/monitor --readings 150'
alias monitor-cpu='~/SystemMonitor/monitor --quick | grep "CPU USAGE"'

# Função para monitorar enquanto roda comando
monitor-while() {
    ~/SystemMonitor/monitor --readings 999 > /tmp/monitor_$$.log &
    MONITOR_PID=$!
    
    # Roda comando do usuário
    "$@"
    
    # Para monitor
    kill $MONITOR_PID 2>/dev/null
    echo "📊 Performance log saved: /tmp/monitor_$$.log"
}

# Uso: monitor-while npm run build
```

### 2. Integração com Neovim

**~/.config/nvim/lua/monitor.lua:**
```lua
-- Comando :MonitorQuick
vim.api.nvim_create_user_command('MonitorQuick', function()
    local output = vim.fn.system('~/SystemMonitor/monitor --quick')
    
    -- Abre buffer flutuante com resultado
    local buf = vim.api.nvim_create_buf(false, true)
    local width = 80
    local height = 30
    
    local win = vim.api.nvim_open_win(buf, true, {
        relative = 'editor',
        width = width,
        height = height,
        col = (vim.o.columns - width) / 2,
        row = (vim.o.lines - height) / 2,
        style = 'minimal',
        border = 'rounded',
        title = ' System Monitor ',
        title_pos = 'center'
    })
    
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(output, '\n'))
    vim.api.nvim_buf_set_option(buf, 'modifiable', false)
    
    -- Fechar com 'q'
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', ':close<CR>', {noremap = true})
end, {})

-- Comando :MonitorCPU (mostra só CPU na statusline)
vim.api.nvim_create_user_command('MonitorCPU', function()
    local output = vim.fn.system('~/SystemMonitor/monitor --quick | grep "CPU USAGE"')
    print(output)
end, {})

-- Keybinding: <leader>ms para monitor quick
vim.keymap.set('n', '<leader>ms', ':MonitorQuick<CR>', {desc = 'System Monitor'})
```

### 3. Menu do macOS (Barra Superior)

Crie um script AppleScript:

**~/Library/Scripts/QuickMonitor.scpt:**
```applescript
#!/usr/bin/osascript

tell application "Terminal"
    activate
    do script "cd ~/SystemMonitor && ./monitor --quick && echo '\nPress any key to close...' && read -n 1"
end tell
```

**Tornar executável:**
```bash
chmod +x ~/Library/Scripts/QuickMonitor.scpt
```

**Adicionar ao menu:**
1. Abra "Automator"
2. Crie novo "Quick Action"
3. Adicione "Run AppleScript"
4. Cole o script
5. Salve como "System Monitor Quick"
6. Vai aparecer em: Finder → Services → System Monitor Quick

### 4. Shortcut Global (Keyboard Maestro / BetterTouchTool)

**Exemplo para Alfred (se tiver):**
```bash
# alfred-monitor.sh
#!/bin/bash
osascript -e 'tell application "Terminal" to do script "~/SystemMonitor/monitor --quick"'
```

---

## 📈 ROADMAP DE MELHORIAS

### Fase 1: Estabilidade (Semana 1-2)
- [ ] Adicionar signal handlers (Ctrl+C)
- [ ] Implementar validação de argumentos
- [ ] Adicionar timeout máximo
- [ ] Criar PID file para lock
- [ ] Adicionar log de erros

### Fase 2: Usabilidade (Semana 3-4)
- [ ] Integração com terminal (aliases)
- [ ] Plugin Neovim
- [ ] Atalho macOS
- [ ] Modo daemon (roda em background)
- [ ] Notificações quando CPU > 80%

### Fase 3: Features (Mês 2)
- [ ] Monitoramento de memória
- [ ] Monitoramento de disco
- [ ] Monitoramento de rede
- [ ] Exportar para JSON/CSV
- [ ] API HTTP (servidor local)

### Fase 4: Avançado (Mês 3+)
- [ ] GUI com SwiftUI
- [ ] Dashboard web (React)
- [ ] Histórico de métricas (SQLite)
- [ ] Gráficos de tendência
- [ ] Alertas por email/Slack
- [ ] Comparação entre períodos

---

## 🎯 CHECKLIST DE SEGURANÇA

Antes de usar em produção:

- [ ] Testar com `--readings 0` (deve ter proteção)
- [ ] Testar Ctrl+C (deve limpar recursos)
- [ ] Testar múltiplas instâncias (deve alertar)
- [ ] Testar com valores extremos (--interval 0.001)
- [ ] Verificar sem permissões (modo degradado)
- [ ] Testar em background (nohup)
- [ ] Verificar leaks de memória (Instruments)
- [ ] Testar em diferentes versões do macOS

---

## 🚨 SINAIS DE PROBLEMA

Fique atento a estes sinais:

```bash
# 1. Processo não termina
ps aux | grep monitor  # Se aparecer após fechar terminal

# 2. CPU alta do próprio monitor
top -pid $(pgrep monitor)  # Deve estar < 1%

# 3. Múltiplas instâncias
pgrep -c monitor  # Deve ser 1 ou 0

# 4. PID file órfão
ls -la /tmp/system_monitor.pid  # Remover se processo não existe
```

---

## 💡 BEST PRACTICES

1. **Sempre use --readings**
   ```bash
   ./monitor --readings 10  # ✅ Seguro
   ./monitor                 # ⚠️  Depende do default
   ```

2. **Use timeout em scripts**
   ```bash
   timeout 60 ./monitor  # Para após 60s
   ```

3. **Monitore o monitor**
   ```bash
   # Em cron job, adicione timeout
   */5 * * * * timeout 30 ~/SystemMonitor/monitor --quick >> ~/monitor.log
   ```

4. **Evite intervalos muito curtos**
   ```bash
   ./monitor --interval 0.1  # ❌ Vai consumir muita CPU
   ./monitor --interval 2    # ✅ Balanceado
   ```

---

## 📝 RESUMO DE RISCOS

| Risco | Severidade | Probabilidade | Mitigação |
|-------|-----------|---------------|-----------|
| Loop infinito | 🔴 Alta | Média | Timeout + validação |
| Vazamento memória | 🟡 Média | Baixa | Signal handlers |
| Processo órfão | 🟡 Média | Média | PID file + cleanup |
| Permissões negadas | 🟢 Baixa | Alta | Error handling |
| Race condition | 🟢 Baixa | Baixa | Thread safety |

**Conclusão**: Riscos são gerenciáveis com as mitigações propostas! ✅
