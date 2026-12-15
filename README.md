# 1. 한글 (Korean)

## 2026 GeForce GPU / Hyper-V 환경 점검 및 가상화 설정 v3.0
- **설계:** 송과체 최주호
- **검수 및 테스트:** 송지동, 이지동
- **목적:** PC별 환경 확인, 최소 50% / 최적 70% / 최대 90% GPU 배분, 가용 VRAM 80% 및 장치 최대 논리 영역 자동 산출

---

### 프로젝트 소개
기존 RTX는 물론 GTX 계열 지포스 그래픽카드에 가상화(Hyper-V) 환경을 튜닝하여, AI 음악·동영상 작업 속도와 게이밍 성능(FPS)을 향상시키는 프로젝트입니다.

1. **GPU 점유율 배분:** 최소 50%, 최적 70%, 최대 90% 설정
2. **가용 VRAM 설정:** 전체 가용 VRAM의 80% 자동 할당
3. **논리 영역 산출:** 장치 최대 논리 영역 자동 설정 (예: GTX 1070 Xtreme 기준 최대 32)

### 실행 및 배포 안내
- **실행 환경:** Windows 10 및 Windows 11의 PowerShell에서 실행하시면 됩니다.
- **성격:** 일반 대중 배포용이 아닌 **개발자용 프로젝트**입니다. 다른 개발자분들이 본 코드를 바탕으로 더 나은 툴로 발전시켜 주시길 바랍니다.

### 감사 인사 (Credits & Acknowledgments)
본 프로젝트는 본인의 기획·설계와 아들들의 테스트, 그리고 **제미나이(Gemini)** 주축의 코드 검증·구현 및 **챗지피티(ChatGPT)**의 기초 구현·점검을 통해 완성되었습니다.

이 시대의 진정한 서포트인 AI 챗지피티와 제미나이에게 깊이 감사드립니다.

**2026년 12월 14일**  
**송과체 최주호, 송과체 이지동 배상**

---

# 2. English

## 2026 GeForce GPU / Hyper-V Environment Check & Virtualization Setup v3.0
- **Designed by:** Juho Choi (Songgwache)
- **Tested & Verified by:** Jidong Song, Jidong Lee
- **Purpose:** Per-PC environment diagnostics, GPU allocation (Min 50% / Optimal 70% / Max 90%), 80% usable VRAM allocation, and automatic calculation of maximum device logical partitions

---

### Overview
This project tunes the Hyper-V virtualization environment for NVIDIA GeForce graphics cards—including both RTX and legacy GTX series—to accelerate AI music/video generation workflows and improve gaming frame rates (FPS).

1. **GPU Resource Allocation:** Configurable profiles for Minimum (50%), Optimal (70%), and Maximum (90%) share
2. **Usable VRAM Allocation:** Automatically configures 80% of available VRAM
3. **Logical Partition Calculation:** Automatically detects or sets the maximum logical partitions supported by the GPU (e.g., 32 partitions tested on GTX 1070 Xtreme)

### Usage & Distribution Notice
- **Environment:** Run via PowerShell on Windows 10 or Windows 11.
- **Intended Audience:** This is a **developer-oriented project**, not intended for general public distribution. Fellow developers are welcome to build upon this foundation and develop it into full-featured tools.

### Credits & Acknowledgments
This project was made possible through my original planning and architecture, hands-on testing by my sons, initial prototyping and checks by **ChatGPT**, and core code refinement, edge-case verification, and implementation support led by **Gemini**.

Heartfelt thanks to ChatGPT and Gemini—true AI partners and supporters of this era.

**December 14, 2026**  
**Respectfully submitted by Juho Choi (Songgwache) & Jidong Lee (Songgwache)**

- **Implementation & Verification:** Assisted by Gemini (code refinement, edge-case checks, and operational testing support).
