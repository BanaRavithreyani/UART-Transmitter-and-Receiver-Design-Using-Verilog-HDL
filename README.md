# UART Transmitter and Receiver Design Using Verilog HDL

## 1. Introduction
This project implements a UART (Universal Asynchronous Receiver/Transmitter) using Verilog HDL. It is designed to transmit and receive 8-bit data using serial communication.

## 2. Objective
- Design a UART transmitter and receiver.
- Convert parallel data into serial data and vice versa.
- Implement FSM-based control logic.
- Verify the design using simulation and waveform analysis.

## 3. UART Configuration

| Parameter | Value |
|---|---|
| Clock Frequency | 100 MHz |
| Baud Rate | 9600 |
| Data Bits | 8 |
| Parity | None |
| Stop Bits | 1 |
| Format | 8N1 |

## 4. Working Principle

The UART transmitter converts 8-bit parallel data into serial data.

The UART receiver receives the serial data and converts it back into 8-bit parallel data.

The received data is compared with the transmitted data to verify correct communication.

## 5. Project Modules

- **uart_tx.v:** Transmits 8-bit data serially.
- **uart_rx.v:** Receives serial data and converts it into parallel data.
- **uart_top.v:** Connects the transmitter and receiver.
- **uart_tb.v:** Tests the functionality of the design.

## 6. Technologies Used

- Verilog HDL
- Xilinx Vivado
- Digital Electronics
- RTL Simulation
- Git and GitHub

## 7. Verification

The design is tested using a Verilog testbench.

Different 8-bit data patterns are transmitted and received to check the functionality.

Waveforms are analyzed to verify data transmission, reception and timing.

## 8. Applications

- FPGA communication
- Microcontroller interfacing
- Serial data communication
- Embedded systems

## 9. Conclusion

This project demonstrates UART serial communication using Verilog HDL. It provides practical knowledge of RTL design, FSM implementation, digital logic and functional verification.
