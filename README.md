# FPGA 센서·스톱워치·시계 통합 시스템 (UART 제어)

Basys3 보드 하나에서 스톱워치, 시계, 초음파 거리 센서(SR04), 온습도 센서(DHT11)를 함께 동작시키고, PC와 UART로 명령과 측정값을 주고받는 Verilog 프로젝트입니다.

- 기간: 2026.08 (반도체 설계 및 검증 교육, 2인 팀 프로젝트)
- 보드 / 툴: Basys3 (Artix-7), Vivado, Verilog
- 담당: UART 데이터 경로 중 ASCII 송신부와 디코더 (`ascii_sender.v`, `ascii_time_sender.v`, `ascii_decoder.v`)
- 발표 자료: [docs/FPGA.Sensor_Stopwatch.UART_presentation.pdf](docs/FPGA.Sensor_Stopwatch.UART_presentation.pdf)

| 스톱워치 | 시계 |
|---|---|
| ![stopwatch](docs/board_stopwatch.jpg) | ![watch](docs/board_watch.jpg) |
| 초음파 거리 (SR04) | 온습도 (DHT11) |
| ![sr04](docs/board_sr04.jpg) | ![dht11](docs/board_dht11.jpg) |

## 기능

| 모드 (sw[4:3]) | FND 표시 | UART 출력 (get 명령) |
|---|---|---|
| 00 | 스톱워치 | 초:1/100초 또는 시:분 (sw[0]) |
| 01 | 시계 | 초:1/100초 또는 시:분 (sw[0]) |
| 10 | 초음파 거리 | 거리 3자리 (cm) |
| 11 | 온도·습도 | 온도:습도 |

PC에서 보내는 UART 명령 (ascii_decoder)

| 입력 | 동작 |
|---|---|
| r / s | 스톱워치 시작 / 정지 |
| c | 초기화 |
| m | 모드 전환 |
| a / n / u / d | 왼쪽 / 오른쪽 / 위 / 아래 버튼과 같은 동작 |
| v | 저장 / 불러오기 |
| get | 현재 모드의 값을 ASCII로 전송 |

PC 터미널(ComPortMaster, 9600bps)에서 명령을 보내고 값을 받은 화면

![uart terminal](docs/uart_terminal.png)

## 구조

![module tree](docs/module_tree.png)

```
PC ── UART RX ──> ascii_decoder ──> 버튼과 같은 제어 신호 ──> stopwatch / watch / sensor
PC <── UART TX <── FIFO <── time_ascii_sender <── 현재 모드의 값 (시간, 거리, 온습도)
```

## 문제 해결: 거리 값에 콜론이 섞여 나온 문제

- 현상: 보드에서 거리 모드로 get을 보내면 거리 값 사이에 시간 형식용 콜론(:)이 섞여 출력됨
- 원인: `time_ascii_sender`의 송신 FSM이 모든 모드에서 D0 → D1 → COLON → D2 → D3 순서를 거치도록 되어 있었음
- 해결: 거리 모드(송신 모듈 기준 sw_mode == 01)일 때는 D0와 COLON 상태를 건너뛰고 D1 → D2 → D3로 바로 가도록 상태 전이를 수정
- 결과: 거리 값이 3자리 숫자로 정상 출력됨

## 폴더

```
rtl/   설계 소스 (top: sensor_stopwatch_watch_uart_fifo.v)
tb/    모듈별 테스트벤치
docs/  보드 동작 사진, 모듈 구조도
Basys-3-Master.xdc   핀 제약
```

## 실행

1. Vivado에서 새 프로젝트를 만들고 `rtl/`의 파일과 `Basys-3-Master.xdc`를 추가
2. top 모듈을 `sensor_stopwatch_watch_uart_fifo`로 지정
3. 합성, 구현 후 Basys3에 다운로드
4. 터미널 프로그램을 9600bps로 연결해 명령 입력
