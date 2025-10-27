#!/bin/bash

# 🛠️ Build Script para System Monitor

set -e  # Exit on error

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║  🛠️  Building MacBook Air Performance Monitor               ║${NC}"
echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
echo ""

# Função para compilar
build_monitor() {
    echo -e "${YELLOW}📦 Compiling source files...${NC}"
    
    swiftc -O -o monitor \
        Domain/Models.swift \
        Infrastructure/MetricsCollectors.swift \
        Application/MonitoringService.swift \
        Presentation/Presenters.swift \
        main.swift
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✅ Build successful!${NC}"
        echo -e "${GREEN}📍 Executable: ./monitor${NC}"
    else
        echo -e "${RED}❌ Build failed!${NC}"
        exit 1
    fi
}

# Função para compilar testes
build_tests() {
    echo -e "${YELLOW}🧪 Compiling tests...${NC}"
    
    swiftc -o test_runner \
        Domain/Models.swift \
        Infrastructure/MetricsCollectors.swift \
        Application/MonitoringService.swift \
        Presentation/Presenters.swift \
        Tests/MonitorTests.swift
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✅ Tests compiled successfully!${NC}"
        echo -e "${GREEN}📍 Test runner: ./test_runner${NC}"
    else
        echo -e "${RED}❌ Test compilation failed!${NC}"
        exit 1
    fi
}

# Função para limpar builds anteriores
clean() {
    echo -e "${YELLOW}🧹 Cleaning previous builds...${NC}"
    rm -f monitor test_runner
    echo -e "${GREEN}✅ Clean complete!${NC}"
}

# Função para rodar o monitor
run() {
    if [ ! -f "./monitor" ]; then
        echo -e "${YELLOW}⚠️  Executable not found. Building...${NC}"
        build_monitor
        echo ""
    fi
    
    echo -e "${BLUE}🚀 Running monitor...${NC}"
    echo ""
    ./monitor "$@"
}

# Função de ajuda
show_help() {
    cat << EOF
${GREEN}MacBook Air Performance Monitor - Build Script${NC}

${YELLOW}Usage:${NC}
  ./build.sh [command] [options]

${YELLOW}Commands:${NC}
  build        Compile the monitor (default)
  test         Compile and run tests
  clean        Remove compiled binaries
  run          Build (if needed) and run monitor
  help         Show this help message

${YELLOW}Examples:${NC}
  ./build.sh                    # Build monitor
  ./build.sh run                # Build and run
  ./build.sh run --quick        # Build and run quick check
  ./build.sh run --readings 20  # Build and run 20 readings
  ./build.sh test               # Build and run tests
  ./build.sh clean              # Clean builds

${YELLOW}After building, you can also run directly:${NC}
  ./monitor                     # Run with defaults
  ./monitor --quick             # Quick snapshot
  ./monitor --readings 30       # 30 readings
  ./monitor --interval 5        # 5 second intervals

EOF
}

# Parse argumentos
case "${1:-build}" in
    build)
        build_monitor
        ;;
    test)
        build_tests
        echo ""
        echo -e "${BLUE}🧪 Running tests...${NC}"
        echo ""
        ./test_runner
        ;;
    clean)
        clean
        ;;
    run)
        shift  # Remove 'run' do array de argumentos
        run "$@"
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}❌ Unknown command: $1${NC}"
        echo ""
        show_help
        exit 1
        ;;
esac

echo ""
