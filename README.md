# 🔐 Laboratório de Força Bruta com Medusa — Kali Linux + Metasploitable 2 + DVWA

> Projeto prático desenvolvido para o desafio de código da **DIO**: *"Explorando Ataques de Força Bruta com Medusa e Kali Linux"*.
> Objetivo: simular, em ambiente **100% controlado e isolado**, ataques de força bruta contra serviços FTP, aplicação web (DVWA) e SMB, documentar o processo e propor medidas de mitigação.

⚠️ **Aviso legal e ético**
Este laboratório foi executado **exclusivamente em máquinas virtuais próprias, isoladas em rede host-only, sem acesso à internet ou a qualquer rede de terceiros**. Os alvos (Metasploitable 2 e DVWA) são sistemas **intencionalmente vulneráveis**, criados para fins educacionais. Realizar estes testes contra sistemas que não sejam seus ou sem autorização expressa é **crime** (Lei 12.737/2012 — Lei Carolina Dieckmann, e dispositivos correlatos). Use este material apenas para estudo e capacitação profissional.

---

## 📋 Sumário

1. [Visão geral](#-visão-geral)
2. [Ambiente de laboratório](#-ambiente-de-laboratório)
3. [Topologia de rede](#-topologia-de-rede)
4. [Reconhecimento (Nmap)](#-reconhecimento-nmap)
5. [Cenário 1 — Força bruta em FTP](#-cenário-1--força-bruta-em-ftp)
6. [Cenário 2 — Automação de login no DVWA](#-cenário-2--automação-de-login-no-dvwa-web-form)
7. [Cenário 3 — Password Spraying em SMB](#-cenário-3--password-spraying-em-smb)
8. [Wordlists utilizadas](#-wordlists-utilizadas)
9. [Resultados e evidências](#-resultados-e-evidências)
10. [Medidas de mitigação](#-medidas-de-mitigação)
11. [Principais aprendizados](#-principais-aprendizados)
12. [Referências](#-referências)

---

## 🧭 Visão geral

| Item | Detalhe |
|---|---|
| Atacante | Kali Linux 2024.x |
| Alvos | Metasploitable 2 (FTP, SMB) + DVWA (Damn Vulnerable Web Application, em baixo nível de segurança) |
| Ferramenta principal | [Medusa](http://www.foofus.net/jmk/medusa/medusa.html) |
| Ferramentas de apoio | Nmap, enum4linux, Burp Suite (opcional) |
| Virtualização | VirtualBox, rede **Host-Only Adapter** |
| Serviços testados | FTP (21/tcp), formulário web de login (DVWA), SMB (445/tcp) |

---

## 🖥️ Ambiente de laboratório

### Máquinas virtuais

| VM | Papel | IP (exemplo) |
|---|---|---|
| Kali Linux | Atacante / auditor | `192.168.56.10` |
| Metasploitable 2 | Alvo (FTP, SMB) | `192.168.56.20` |
| DVWA (pode rodar na própria Metasploitable 2 ou em VM separada com XAMPP/Docker) | Alvo (login web) | `192.168.56.20` ou `192.168.56.30` |

### Passo a passo da configuração

1. **VirtualBox → Arquivo → Gerenciador de Redes Hosts-only** → criar uma rede `vboxnet0` (ex.: `192.168.56.1/24`, DHCP desabilitado ou configurado).
2. Em cada VM (Kali e Metasploitable 2): **Configurações → Rede → Adaptador 1 → Host-only Adapter → vboxnet0**.
3. Ligar as VMs e validar conectividade:
   ```bash
   # Na Kali
   ip a                      # confirmar IP na faixa 192.168.56.0/24
   ping -c 3 192.168.56.20   # testar alcance ao Metasploitable 2
   ```
4. Subir o DVWA (se usado separadamente):
   ```bash
   # Dentro da VM alvo
   sudo service apache2 start
   sudo service mysql start
   ```
   Acessar `http://192.168.56.20/dvwa` → **Setup** → *Create / Reset Database* → ajustar **DVWA Security Level** para `low` (facilita a reprodução didática do ataque).

> 💡 **Isolamento de rede**: manter o adaptador em modo *Host-only* garante que nenhum pacote saia para a rede real/internet — item essencial de segurança operacional do laboratório.

---

## 🗺️ Topologia de rede

```
┌────────────────────┐        vboxnet0 (host-only)        ┌─────────────────────────┐
│   Kali Linux        │ 192.168.56.10          192.168.56.20│  Metasploitable 2        │
│   (Atacante)        │◄───────────────────────────────────►│  FTP / SMB / DVWA        │
└────────────────────┘                                      └─────────────────────────┘
```

---

## 🔎 Reconhecimento (Nmap)

Antes de qualquer ataque, mapeamento dos serviços expostos no alvo:

```bash
sudo nmap -sV -p- 192.168.56.20
```

Saída esperada (resumo típico do Metasploitable 2):

```
PORT    STATE SERVICE     VERSION
21/tcp  open  ftp         vsftpd 2.3.4
22/tcp  open  ssh         OpenSSH 4.7p1
139/tcp open  netbios-ssn Samba smbd 3.X
445/tcp open  netbios-ssn Samba smbd 3.X
80/tcp  open  http        Apache httpd 2.2.8
```

Essas informações orientam quais módulos do Medusa usar (`ftp`, `web-form`, `smbnt`).

---

## 🎯 Cenário 1 — Força bruta em FTP

**Serviço:** vsftpd 2.3.4 (porta 21)
**Objetivo:** validar se credenciais fracas permitem login via FTP.

```bash
medusa -h 192.168.56.20 \
       -U wordlists/users.txt \
       -P wordlists/passwords.txt \
       -M ftp \
       -t 4 -f
```

**Parâmetros:**
- `-h` → host alvo
- `-U` / `-P` → wordlists de usuários e senhas
- `-M ftp` → módulo do protocolo FTP
- `-t 4` → 4 threads paralelas (ajuste conforme a estabilidade do alvo)
- `-f` → interrompe assim que a primeira credencial válida é encontrada

📄 Script completo: [`scripts/ftp_bruteforce.sh`](scripts/ftp_bruteforce.sh)

**Validação de acesso obtido:**
```bash
ftp 192.168.56.20
# usuário/senha encontrados pelo Medusa
ls
```

---

## 🎯 Cenário 2 — Automação de login no DVWA (web-form)

**Serviço:** formulário HTTP de login do DVWA (nível de segurança *low*)
**Objetivo:** automatizar tentativas de login via POST, simulando um ataque de credential stuffing/brute force contra uma aplicação web.

1. Capturar a requisição de login (via *Inspecionar elemento* do navegador ou Burp Suite) para identificar os campos do formulário e o cookie de sessão (`PHPSESSID`) + token de segurança (quando habilitado).
2. Montar o comando do Medusa com o módulo `web-form`:

```bash
medusa -h 192.168.56.20 \
       -U wordlists/users.txt \
       -P wordlists/passwords.txt \
       -M web-form \
       -m FORM:"/dvwa/login.php" \
       -m DENY-SIGNAL:"login.php" \
       -m FORM-DATA:"username=&password=&Login=Login" \
       -T 4
```

> ⚠️ A sintaxe exata do módulo `web-form` varia conforme a versão do Medusa; é necessário ajustar os campos `FORM-DATA` com os nomes reais capturados no HTML do formulário e manter o **cookie de sessão** válido (`-m COOKIE:"PHPSESSID=..."`) quando o DVWA exigir sessão ativa antes do login.

📄 Script completo (com instruções de captura do formulário): [`scripts/dvwa_bruteforce.sh`](scripts/dvwa_bruteforce.sh)

**Validação:** logar manualmente no DVWA com a credencial encontrada e confirmar acesso ao painel autenticado.

---

## 🎯 Cenário 3 — Password Spraying em SMB

**Serviço:** Samba (porta 445), Metasploitable 2
**Objetivo:** enumerar usuários válidos e testar *password spraying* (poucas senhas comuns contra muitos usuários — reduz o risco de lockout e é a técnica mais usada em ataques reais).

**Enumeração de usuários:**
```bash
enum4linux -U 192.168.56.20
# ou
rpcclient -U "" -N 192.168.56.20 -c "enumdomusers"
```

**Password spraying com Medusa:**
```bash
medusa -h 192.168.56.20 \
       -U wordlists/smb_users.txt \
       -p 'Senha@123' \
       -M smbnt \
       -t 2
```

> Note o uso de `-p` (uma única senha fixa) em vez de `-P` (lista de senhas) — essa é a diferença técnica entre *brute force* clássico e *password spraying*: aqui testamos **uma senha comum contra vários usuários**, minimizando bloqueios de conta.

📄 Script completo: [`scripts/smb_spray.sh`](scripts/smb_spray.sh)

---

## 📝 Wordlists utilizadas

Wordlists simples e didáticas, criadas manualmente para o laboratório (não é recomendado usá-las fora de ambiente de teste):

- [`wordlists/users.txt`](wordlists/users.txt) — usuários comuns/padrão
- [`wordlists/passwords.txt`](wordlists/passwords.txt) — senhas fracas/comuns
- [`wordlists/smb_users.txt`](wordlists/smb_users.txt) — usuários enumerados via `enum4linux`/`rpcclient`

> Para testes mais realistas, listas como `rockyou.txt` (já incluída no Kali em `/usr/share/wordlists/rockyou.txt.gz`) e `SecLists` (https://github.com/danielmiessler/SecLists) são referências de mercado.

---

## 📸 Resultados e evidências

> Adicione aqui suas capturas de tela reais (pasta `/images`), por exemplo:

| Evidência | Descrição |
|---|---|
| `images/01-nmap-scan.png` | Varredura Nmap mostrando serviços abertos |
| `images/02-medusa-ftp.png` | Credencial válida encontrada via FTP |
| `images/03-ftp-login.png` | Login FTP validado manualmente |
| `images/04-medusa-dvwa.png` | Execução do Medusa contra o formulário DVWA |
| `images/05-dvwa-login.png` | Acesso autenticado ao painel do DVWA |
| `images/06-enum4linux.png` | Usuários enumerados via SMB |
| `images/07-medusa-smb.png` | Password spraying bem-sucedido em SMB |

### Tabela de resultados (exemplo a preencher)

| Serviço | Usuário | Senha | Status | Tempo aproximado |
|---|---|---|---|---|
| FTP | `msfadmin` | `msfadmin` | ✅ Sucesso | ~2s |
| DVWA | `admin` | `password` | ✅ Sucesso | ~5s |
| SMB | `msfadmin` | `Senha@123` | ✅ Sucesso | ~3s |

---

## 🛡️ Medidas de mitigação

| Risco identificado | Recomendação |
|---|---|
| Senhas fracas/padrão em serviços de rede | Política de senha forte (mínimo 12 caracteres, complexidade, sem padrões previsíveis) e proibição de credenciais padrão de fábrica |
| Ausência de limite de tentativas | Implementar **bloqueio de conta** (account lockout) após N tentativas falhas (ex.: `fail2ban` para FTP/SSH, `mod_security`/WAF para aplicações web) |
| FTP em texto claro | Substituir FTP por **SFTP/FTPS**; nunca trafegar credenciais sem criptografia |
| Formulário web sem proteção anti-automação | Adicionar **CAPTCHA**, *rate limiting* por IP, e **MFA** (autenticação multifator) |
| SMB exposto sem segmentação | Restringir SMB (445/139) a redes internas via firewall; desabilitar SMBv1; aplicar patches |
| Falta de monitoramento | Centralizar logs (SIEM), alertas para múltiplas tentativas de autenticação falhas em curto intervalo |
| Enumeração de usuários via SMB nulo/anônimo | Desabilitar sessões nulas (`restrict anonymous`), revisar permissões do Samba |
| Falta de resposta a incidentes | Runbook de resposta a tentativas de brute force detectadas (bloqueio automático de IP, notificação da equipe de segurança) |

---

## 📚 Principais aprendizados

- A diferença prática entre **brute force** (muitas senhas × um usuário) e **password spraying** (uma senha × muitos usuários) e por que a segunda é mais furtiva em ambientes reais.
- Como o Medusa estrutura módulos por protocolo (`ftp`, `web-form`, `smbnt`, `ssh`, etc.) e como isso se aplica a diferentes superfícies de ataque.
- A importância da **enumeração prévia** (Nmap, enum4linux) antes de qualquer tentativa de autenticação — atacar "às cegas" é ineficiente e ruidoso.
- Como ataques simples de automação expõem falhas de design (ausência de lockout, CAPTCHA, rate limiting) que são triviais de corrigir, mas frequentemente negligenciadas.
- A importância de conduzir todo teste de segurança em **ambiente isolado, autorizado e documentado** — tanto por questões éticas quanto legais.

---

## 🔗 Referências

- [Medusa — Documentação oficial](http://www.foofus.net/jmk/medusa/medusa.html)
- [Kali Linux — Site Oficial](https://www.kali.org/)
- [DVWA — Damn Vulnerable Web Application](http://www.dvwa.co.uk/)
- [Nmap — Manual Oficial](https://nmap.org/book/)
- [Metasploitable 2 — Documentação](https://docs.rapid7.com/metasploit/metasploitable-2/)
- [SecLists — Wordlists para testes de segurança](https://github.com/danielmiessler/SecLists)
- [OWASP — Testing for Brute Force](https://owasp.org/www-project-web-security-testing-guide/)

---

## 👤 Autor

Projeto desenvolvido como parte do desafio de código da [DIO — Digital Innovation One](https://www.dio.me/).

> Sinta-se à vontade para abrir *issues* ou sugerir melhorias neste repositório.
