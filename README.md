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

## UART 수신: 16배 오버샘플링

- 9600bps 기준 baud tick을 16배로 만들어(`baud_tick_x16`) 수신 FSM이 비트 하나를 16번 나눠 봄
- RX가 LOW인 상태가 8 tick(비트 길이의 절반) 이어져야 시작 비트로 인정하고, 중간에 HIGH가 되면 카운트를 0으로 되돌려 짧은 잡음은 무시
- 시작 비트 중앙에 맞춘 뒤 16 tick마다 데이터 비트를 캡처하므로, 8개 데이터 비트를 모두 비트 중앙에서 샘플링 (LSB first)
- 정지 비트까지 확인한 뒤 `rx_done`을 1클럭 펄스로 내보내 `ascii_decoder`가 바이트 단위로 처리

## 검증

내가 맡은 ASCII 송신부와 디코더는 모듈별 테스트벤치로 먼저 확인한 뒤 top에 붙였습니다.

| 테스트벤치 | 확인 내용 |
|---|---|
| `tb_ascii_decoder.v` | r, s, c, m, a, n, u, d 8문자가 각각 맞는 출력 펄스를 만드는지, "get"일 때만 `o_get`이 나오고 "gxt"처럼 순서가 틀리면 나오지 않는지 |
| `tb_ascii_sender.v` | 버튼 이벤트 7종이 1클럭 펄스로 들어올 때 `tx_data`가 r, s, c, m, a, n, u, d로 맞게 인코딩되는지 (run 상태에 따라 r / s 구분) |
| `tb_time_ascii_sender.v` | sw_mode를 바꿔 가며 get을 보내 시간, 거리, 온습도 세 데이터 경로가 각각 맞는 형식으로 나가는지 |
| `tb_main_test.v` | top에서 버튼 입력 시나리오 |

<img src="docs/sim_ascii_decoder.png" width="640">

UART FIFO는 랜덤 push/pop을 반복하면서 `rdata`를 기대값 큐(`compare_buffer`)와 매 클럭 비교하는 자가 검증 테스트벤치로 확인했습니다 (팀원 담당, 테스트벤치는 이 저장소에 없음, 발표 자료 30~31쪽).

<img src="docs/sim_fifo_random.png" width="640">

## 타이밍

100MHz 제약에서 Setup WNS 3.271ns, Hold WHS 0.037ns로 모든 타이밍 제약을 만족했습니다.

<img src="docs/timing_summary.png" width="640">

## 문제 해결

### 1. 모드를 바꿔도 FND에 스톱워치 값만 표시됨

- 현상: SR04 모드로 바꿔도 FND에 스톱워치 값이 계속 표시됨
- 원인: `fnd_controller`에서 mux_4x1 출력 `w_bcd_final`을 선언하지 않아 4비트 중 1비트만 연결되고 나머지는 floating. 또 mux_2x1 안에서 `mux_out` 대신 오타인 `mux_sout`에 대입해 출력 포트가 구동되지 않음
- 해결: `wire [3:0] w_bcd_final;` 선언 추가, `mux_sout` 오타 수정
- 결과: 모드에 따라 거리 값이 정상 표시됨

### 2. 거리 값에 콜론이 섞여 나온 문제

- 현상: 보드에서 거리 모드로 get을 보내면 거리 값 사이에 시간 형식용 콜론(:)이 섞여 출력됨
- 원인: `time_ascii_sender`의 송신 FSM이 모든 모드에서 D0 → D1 → COLON → D2 → D3 순서를 거치도록 되어 있었음
- 해결: 거리 모드(송신 모듈 기준 sw_mode == 01)일 때는 D0와 COLON 상태를 건너뛰고 D1 → D2 → D3로 바로 가도록 상태 전이를 수정
- 결과: 거리 값이 3자리 숫자로 정상 출력됨

## 폴더

```
rtl/   설계 소스 (top: sensor_stopwatch_watch_uart_fifo.v)
tb/    모듈별 테스트벤치
docs/  보드 동작 사진, 모듈 구조도, 시뮬레이션 파형, 타이밍 요약, 발표 자료(PDF)
Basys-3-Master.xdc   핀 제약
```

## 실행

1. Vivado에서 새 프로젝트를 만들고 `rtl/`의 파일과 `Basys-3-Master.xdc`를 추가
2. top 모듈을 `sensor_stopwatch_watch_uart_fifo`로 지정
3. 합성, 구현 후 Basys3에 다운로드
4. 터미널 프로그램을 9600bps로 연결해 명령 입력
