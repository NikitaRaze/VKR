# DE2-115 — Nios II и двумерное ДКП

Откройте `DE2_115_TestXstA.qpf` в Quartus II 11.0 SP1. Верхний уровень проекта — графическая схема `DE2_115_TestXstA.bdf`. В Project Navigator → Files откройте её двойным щелчком. В Hierarchy корнем должен быть `DE2_115_TestXstA`. Для сборки выберите Processing → Start Compilation (Ctrl+L). Частота CLOCK_50 равна 50 МГц. Сохраняйте структуру каталогов ВКР, поскольку исходники DCT подключены по относительным путям.

Исходная схема сохранена в `DE2_115_TestXstA.bdf.original`. В рабочей BDF сохранены PLL, счётчик, кнопки и светодиоды. Удалены старый вычислитель HDL_DUT, его схема задержки cu_delay и подключения внешнего интерфейса into_extfunc. Ускоритель DCT расположен в системе NiosSystem (inst8). Нажатие KEY[0] сбрасывает PLL. После захвата частоты выход locked снимает сброс NiosSystem. Инвертированный KEY[1] подключён к младшему разряду входного PIO.

```text
DE2_115_TestXstA.bdf
  altpll0 (inst) → c0, 50 МГц → lpm_counter0 (inst1) → LEDG[7]
  NiosSystem (inst8, тот же c0)
    cpu_0.data_master → Avalon-MM → dct_sopc_0.s1
      dct_sopc → dct_avalon_top → PeakRDL, RAM → 2D DCT → FIFO
```

## Компонент SOPC Builder

В Quartus II 11.0 SP1 откройте Tools → SOPC Builder и выберите `NiosSystem.sopc`. В таблице системы уже есть `dct_sopc_0`, подключённый к `cpu_0.data_master`. В каталоге компонентов он находится в группе **VKR → 2D DCT 8x8 (Avalon-MM)**. Повторно добавлять компонент не требуется.

### Где находятся исходники и параметры

1. В левой панели **Component Library → Project → VKR** выберите **2D DCT 8x8 (Avalon-MM)** и нажмите **Edit…** под деревом слева. После анализа нажмите **Close → HDL Files**. Для всех 11 файлов выбраны **Synth** и **Sim**. В столбце **Top** отмечен только `dct_sopc.sv`. Чтобы увидеть его, прокрутите список вниз.
2. Двойной щелчок по строке **dct_sopc_0** в центральной таблице открывает **Edit Module**. Параметр `DCT_VERSION` задаёт значение регистра `VERSION` по формуле `major * 65536 + minor`. Оставьте `65536` для версии 1.0, которую проверяет `dct_test.c`.
3. После редактирования компонента сохраните его через **Finish** и выполните **Generate** для системы. Если SOPC Builder был открыт до замены описания, закройте и заново откройте `NiosSystem.sopc`.

| Уровень | Файлы в HDL Files |
|---|---|
| Адаптер SOPC Builder и верхний уровень Avalon-MM | `dct_sopc.sv`, `dct_avalon_top.sv` |
| Интерфейс и регистры PeakRDL | `avalon_mm_intf.sv`, `dct_regs_pkg.sv`, `dct_regs.sv`, `dct_avalon_wrapper.sv` |
| Входная RAM и выходной FIFO | `dct_mm_input_ram.sv`, `dct_fifo.sv` |
| Вычисления и транспонирование | `../rtl/dct8_1d_pipeline.sv`, `../rtl/parallel_transpose_8x8.sv`, `../rtl/top_2d_dct_8x8.sv` |

В исходном проекте `into_extfunc` передавал сигналы через внешний порт в BDF. Здесь весь тракт обработки входит в компонент. Второй экземпляр DCT в BDF и отдельные назначения файлов DCT в QSF не нужны.

На уровне `dct_avalon_top` порты `i_avalon_*` и `o_avalon_*` подключены к `avalon_if` с шириной данных 32 бита и адреса 16 бит. Сброс `i_rst` активен при единице, внутри ядра `i_rst_n` активен при нуле. Сигналы `o_avalon_response` и `o_avalon_writeresponsevalid` остаются внутри адаптера SOPC Builder 11.

- [dct_sopc_hw.tcl](dct_sopc_hw.tcl) описывает интерфейсы clock, reset и s1, список исходников и размер окна.
- [dct_sopc.sv](dct_sopc.sv) расширяет локальный четырёхбитный адрес слова до 16 бит нулями и регистрирует ответ чтения на один такт. Сигнал `i_avalon_chipselect` разрешает доступ. Сброс активен при единице. У старого интерфейса SOPC нет канала response. Состояние ускорителя программа проверяет через STATUS и ERROR.
- SOPC Builder создаёт `dct_sopc_0.v`, `NiosSystem.v`, `NiosSystem.bsf`, `NiosSystem.qip` и `NiosSystem.sopcinfo`. Файлы SystemVerilog входят в проект через QIP. Пути к исходникам DCT в QIP отсчитываются от каталога файла NiosSystem.qip.
- В ModelSim используется та же система `NiosSystem.v` с тем же адаптером. Файл `de2_115_dct.sv` повторяет подключение контактов BDF. Сигналы DCT видны по пути `dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct`.

Режим памяти рассчитан на 1–4 блока за запуск. Потоковый Avalon-ST остаётся отдельным проектным вариантом. Прежние `into_extfunc_0` и `dct_index_bridge.v` в рабочую систему не входят.

## Как работает тест

1. После сброса Nios II запускает программу из 8 КиБ встроенной памяти процессора. В ней находятся пиксели и эталон. Память процессора и входная RAM ускорителя — разные модули.
2. Программа `software/NiosSystem/dct_test.c` проверяет VERSION, сбрасывает DCT и ждёт READY. Затем для каждого из 256 пикселей записывает MEM_ADDR, MEM_IN_DATA и MEM_CMD = 1. Вход уже центрирован. Каждый пиксель занимает младшие 9 бит.
3. Программа задаёт BLOCK_COUNT = 4 и START = 3 (запуск и режим памяти). Ускоритель читает из RAM по строке из 8 пикселей, вычисляет ДКП и помещает в FIFO 32 столбца по 8 коэффициентов.
4. После DONE процессор последовательно задаёт MEM_ADDR от 0 до 255 и MEM_CMD = 2, ждёт MEM_RD_VALID и читает MEM_OUT_DATA. Для каждого значения он восстанавливает знак по биту 10 и сравнивает результат с эталоном. Адрес коэффициента равен `64 × блок + 8 × столбец + строка`, нумерация с нуля.

### Адреса Nios II

Окно DCT занимает 64 байта с 0x5080 по 0x50BF. В `software/NiosSystem_bsp/system.h` база задаётся макросом `DCT_SOPC_0_BASE`. Второй аргумент IORD и IOWR — индекс 32-битного слова. Например, `IOWR(DCT_SOPC_0_BASE, 5, 4)` задаёт четыре блока одной записью по адресу 0x5094.

| Слово | Адрес | Регистр |
|---:|---|---|
| 0 | 0x5080 | VERSION |
| 1 | 0x5084 | RESET |
| 2 | 0x5088 | START |
| 3 | 0x508C | STATUS |
| 4 | 0x5090 | ERROR |
| 5 | 0x5094 | BLOCK_COUNT |
| 6 | 0x5098 | MEM_IN_DATA |
| 7 | 0x509C | MEM_ADDR |
| 8 | 0x50A0 | MEM_CMD |
| 9 | 0x50A4 | MEM_OUT_DATA |
| 10–15 | 0x50A8–0x50BF | Резерв |

После изменения конфигурации в SOPC Builder выполните Generate, затем в Eclipse для `NiosSystem_bsp` выберите Nios II → Generate BSP и соберите BSP и приложение. Для обновления встроенной программы пересоберите HEX и SOF по инструкции ниже. Старый ELF для адреса 0x5060 несовместим с этой версией системы.

Если на этом ПК старый Cygwin выдаёт ошибку fork на этапе Classic после создания нового PTF, проверьте наличие `MODULE dct_sopc_0` в свежем `NiosSystem.ptf` и выполните в PowerShell из папки проекта

```powershell
$q = 'C:/altera/11.0sp1/quartus'
$env:QUARTUS_ROOTDIR = $q
$env:SOPC_KIT_NIOS2 = 'C:/altera/11.0sp1/nios2eds'
$env:SOPC_BUILDER_PATH = "$q/sopc_builder"
$env:SOPC_PERL = "$q/bin/perl"
$env:Path = "$q/bin;$q/sopc_builder/bin;$q/bin/perl/bin;$env:Path"
& "$q/bin/perl/bin/perl.exe" "$q/sopc_builder/bin/sopc_builder_classic.pl" "-this=$q/sopc_builder/bin" --classic --generate "$((Get-Location).Path.Replace('\','/'))/NiosSystem.ptf"
```

Проверьте сообщение `SUCCESS: SYSTEM GENERATION COMPLETED` в журнале и наличие `dct_sopc_0 the_dct_sopc_0` в `NiosSystem.v`.

## Запуск на плате

1. В Quartus откройте Tools → Programmer, выберите USB-Blaster и режим JTAG.
2. Выберите `DE2_115_TestXstA.sof` для EP4CE115F29C7, отметьте Program/Configure и нажмите Start. Программа уже включена в образ через `onchip_memory2_0.hex`.
3. Нажмите и отпустите KEY[0] для повторного теста. Проверка запускается автоматически. При открытом Nios II Terminal результат также передаётся по JTAG UART, если в буфере есть место.

Код PIO читается как `{LEDR[8], LEDG[6:0]}`. При успехе горят LEDG[0] и LEDR[0], а LEDR[8] погашен. При ошибке загорается LEDR[8]. LEDG[7] мигает от бита 24 счётчика независимо от результата проверки.

LEDR[3:0] повторяют биты PIO 3–0, LEDR[4] подключён к таймеру, LEDR[8:5] повторяют биты PIO 7–4. Как в исходной BDF, передатчик UART подключён к LEDR[9], вход RX удерживается в единице. Терминал программы работает через JTAG UART. Для LEDR[10] исходный выход TRI отключён сигналом GND. Предупреждения Quartus об отключённом TRI и трассировке второго выхода PLL относятся к этой ветви.

| Код PIO | Результат |
|---|---|
| 0x40 | Проверка идёт, состояние кратковременное |
| 0x01 | Все 256 коэффициентов совпали, флаги ошибок равны нулю |
| 0x81 | Не совпала версия DCT |
| 0x82 | Нет готовности после сброса |
| 0x83 | Нет завершения вычислений |
| 0x84 | Нет подтверждения чтения коэффициента |
| 0x85 | Расхождение с эталоном |
| 0x86 | Установлены флаги ошибок DCT |

В Nios II SBT for Eclipse импортируйте существующие проекты `software/NiosSystem_bsp` и `software/NiosSystem` через Import → Existing Projects into Workspace. Для отладки используйте `software/NiosSystem/cpu_0.elf`. Смотрите переменные `coefficients`, `mismatches`, `last_status` и `error_flags`. Папка `hal_bsp` относится к другому варианту проекта.

## Пересборка

Из папки проекта в PowerShell запустите одну из команд. Скрипт использует Quartus и Nios II EDS из `C:\altera\11.0sp1` и уже собранную библиотеку из `software/NiosSystem_bsp`.

```powershell
.\build_dct.ps1 -SoftwareOnly  # Обновить заголовок, ELF и HEX
.\build_dct.ps1                # Дополнительно пересобрать SOF
```

Файл `dct_image.h` создаётся из `../test_data/photo_16x16_input.txt` и `../test_data/photo_16x16_coeffs.txt`. Сначала идут размеры 16 16, затем 256 чисел в порядке обработки блоков. Для смены картинки обновите оба файла. После изменения программы для автономного старта с новым кодом нужен новый SOF.

## Сквозная симуляция

В Transcript ModelSim-Altera 6.5b выполните

```tcl
cd C:/UFY/VKR/DE2_115_SOPC_Test_XstA
do run_dct.do
```

Скрипт загружает модель Nios II из `cpu_0.vo`, модели PLL и счётчика из `rtl` и библиотеку памяти Quartus 11.0 SP1. В `dct_sim` создаётся образ памяти процессора из того же HEX, что использует Quartus. Тестбенч подаёт тактовый сигнал и сброс. Все обращения к DCT выполняет программа Nios II. Тест проверяет захват частоты PLL, код PIO на светодиодах, отсутствие аппаратных ошибок и число операций.

Ожидаемая строка в Transcript — `PASS: Nios II firmware, 256 pixels, 32 columns, 256 coefficients`. Остановка на `$finish` после PASS штатная. Для повторного прогона после остановки выполните `abort`, затем `quit -sim`, перейдите в каталог проекта и снова выполните `do run_dct.do`.
