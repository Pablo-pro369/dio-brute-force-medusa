# Auditoria de Credenciais e Simulação de Força Bruta com Kali Linux e Medusa

> **Aviso Ético e Legal:** Este projeto foi desenvolvido exclusivamente para fins educacionais em um **ambiente de laboratório isolado e controlado** (VirtualBox em rede Host-Only), utilizando sistemas intencionalmente vulneráveis (**Metasploitable 2** e **DVWA**). A execução dessas técnicas contra sistemas de terceiros sem autorização prévia e formal é ilegal.

---

## Sobre o Projeto

Este repositório documenta a implementação prática do desafio da **DIO (Digital Innovation One)** focado em testes de intrusão de credenciais com **Kali Linux** e **Medusa**. O objetivo é compreender como funcionam ataques automatizados contra serviços de rede e aplicações web, validar acessos obtidos e propor medidas concretas de defesa e *hardening*.

### Objetivos Abordados
- Configuração de laboratório virtual isolado entre **Kali Linux** (atacante) e **Metasploitable 2** (alvo).
- Enumeração de serviços e usuários na rede local.
- Simulação de ataque de força bruta contra o serviço **FTP**.
- Automação de tentativas de login em formulário web (**DVWA**).
- Execução de **Password Spraying** contra o serviço **SMB** após enumeração de contas.
- Validação dos acessos encontrados e documentação de medidas de mitigação.

---

## Estrutura do Repositório

```text
.
├── README.md                         # Documentação completa do laboratório e resultados
├── .gitignore                        # Ignora logs temporários e arquivos locais de evidência
├── images/                           # Pasta destinada às capturas de tela (prints do laboratório)
├── scripts/
│   ├── 01_recon_lab.sh               # Script de reconhecimento (Nmap + enum4linux)
│   └── 02_medusa_attacks.sh          # Script com os cenários controlados usando Medusa
└── wordlists/
    ├── users.txt                     # Lista enxuta de usuários comuns e padrão do Metasploitable 2
    ├── passwords.txt                 # Wordlist didática para testes em FTP
    ├── dvwa_passwords.txt            # Wordlist didática para o módulo Brute Force do DVWA
    └── spraying_passwords.txt        # Lista reduzida de senhas para Password Spraying em SMB
```

---

## 1. Configuração do Ambiente (VirtualBox)

O laboratório utiliza duas máquinas virtuais conectadas em uma rede isolada sem acesso externo direto entre atacante/alvo pela internet pública:

| Máquina | Função | Sistema | Adaptador de Rede | IP Exemplo (Host-Only) |
| :--- | :--- | :--- | :--- | :--- |
| **Atacante** | Auditoria / Ataque | Kali Linux | Host-Only (`vboxnet0`) | `192.168.56.101` |
| **Alvo** | Serviços Vulneráveis | Metasploitable 2 | Host-Only (`vboxnet0`) | `192.168.56.102` |

### Passo a passo no VirtualBox
1. Acesse **Arquivo > Gerenciador de Rede de Hospedeiros** (ou *Host Network Manager*) e confirme a existência da interface `VirtualBox Host-Only Ethernet Adapter` (geralmente na faixa `192.168.56.0/24` com DHCP habilitado).
2. Nas configurações de **Rede** das VMs **Kali Linux** e **Metasploitable 2**, configure o **Adaptador 1** como **Placa em modo exclusivo de hospedeiro (Host-Only Adapter)**.
3. *(Opcional no Kali)* Caso precise atualizar pacotes ou instalar ferramentas antes dos testes, mantenha um segundo adaptador em **NAT** temporariamente e remova/desative durante os testes isolados.
4. Descubra o IP de cada VM com `ip a` (ou `ifconfig`) e valide a comunicação entre elas:

```bash
ping -c 3 192.168.56.102
```

---

## 2. Reconhecimento e Enumeração

Antes de executar qualquer teste de autenticação, realizamos a identificação das portas e serviços ativos no alvo com o **Nmap**:

```bash
nmap -sV -Pn -p 21,80,139,445 192.168.56.102
```

- **Porta 21/tcp**: Serviço FTP (`vsftpd`).
- **Porta 80/tcp**: Servidor HTTP Apache hospedando o **DVWA** (`http://192.168.56.102/dvwa/`).
- **Portas 139 e 445/tcp**: Serviços NetBIOS / SMB (`Samba`).

> **Dica:** Você pode automatizar essa etapa no Kali executando `./scripts/01_recon_lab.sh 192.168.56.102`.

---

## 3. Cenários de Ataque Simulados com Medusa

O **Medusa** é uma ferramenta modular de auditoria de login paralela e rápida. Principais parâmetros utilizados nos testes:
- `-h`: IP ou hostname do alvo.
- `-u` / `-U`: Usuário único ou arquivo com lista de usuários.
- `-p` / `-P`: Senha única ou arquivo com lista de senhas.
- `-M`: Módulo do serviço alvo (`ftp`, `web-form`, `smbnt`).
- `-m`: Parâmetros específicos do módulo escolhido.
- `-t`: Quantidade de tentativas simultâneas (*threads*).
- `-f`: Interrompe a varredura no host ao encontrar a primeira credencial válida.
- `-O`: Salva os registros de execução em um arquivo de log.

---

### Cenário 1: Força Bruta em FTP

O protocolo FTP transmite credenciais em texto claro por padrão e, sem bloqueio de tentativas, permite testar múltiplas combinações rapidamente.

#### Comando executado
```bash
medusa -h 192.168.56.102 \
       -U wordlists/users.txt \
       -P wordlists/passwords.txt \
       -M ftp \
       -t 4 \
       -f
```

#### Validação do acesso
Ao identificar uma credencial válida (ex.: `msfadmin:msfadmin` ou `user:user`, conforme configuração da VM alvo), validamos o login manualmente:

```bash
ftp 192.168.56.102
```
Após autenticar, comandos como `ls` e `pwd` confirmam o acesso ativo ao diretório do usuário.

---

### Cenário 2: Automação de Tentativas em Formulário Web (DVWA)

O **DVWA (Damn Vulnerable Web Application)** está disponível no Metasploitable 2 em `http://192.168.56.102/dvwa/`.

#### Preparação do ambiente DVWA
1. Acesse `http://192.168.56.102/dvwa/` no navegador do Kali Linux.
2. Faça login com as credenciais padrão do laboratório (`admin` / `password`).
3. Em **DVWA Security**, defina o nível como **Low** e clique em *Submit*.
4. Navegue até **Brute Force** (`/dvwa/vulnerabilities/brute/`).
5. Abra as Ferramentas de Desenvolvedor (`F12` > *Storage/Application* > *Cookies*) e copie o valor do cookie `PHPSESSID`.

#### Comando executado
No nível *Low*, o formulário de brute force do DVWA envia parâmetros via método `GET` (`username`, `password` e `Login=Login`) e exige a sessão autenticada no cabeçalho `Cookie`:

```bash
medusa -h 192.168.56.102 \
       -u admin \
       -P wordlists/dvwa_passwords.txt \
       -M web-form \
       -m FORM:"/dvwa/vulnerabilities/brute/" \
       -m FORM-DATA:"get?username=&password=&Login=Login" \
       -m DENY-SIGNAL:"Username and/or password incorrect." \
       -m CUSTOM-HEADER:"Cookie: PHPSESSID=COLE_SEU_PHPSESSID_AQUI; security=low" \
       -t 2 \
       -f
```

- **`FORM`**: Caminho relativo do formulário web.
- **`FORM-DATA`**: Método HTTP e campos do formulário (usuário e senha vazios são preenchidos pelo Medusa na ordem definida).
- **`DENY-SIGNAL`**: Mensagem retornada pelo servidor quando o login falha; quando ela **não** aparece na resposta, o Medusa identifica sucesso.
- **`CUSTOM-HEADER`**: Injeta o cookie de sessão necessário para acessar a página interna do DVWA.

#### Validação do acesso
Insira a senha descoberta diretamente na tela `/dvwa/vulnerabilities/brute/` do navegador e confirme a exibição da mensagem de boas-vindas (`Welcome to the password protected area admin`).

---

### Cenário 3: Password Spraying em SMB com Enumeração de Usuários

Diferente do ataque de força bruta tradicional (que testa várias senhas contra um único usuário, podendo acionar bloqueios de conta), o **Password Spraying** testa **uma ou poucas senhas comuns contra diversos usuários enumerados**, reduzindo o risco de bloqueio (*account lockout*).

#### Etapa A — Enumeração de usuários SMB
Antes de testar senhas, identificamos contas válidas no sistema alvo:

```bash
# Usando enum4linux
enum4linux -U 192.168.56.102

# Ou via script NSE do Nmap
nmap -Pn -p 139,445 --script smb-enum-users 192.168.56.102
```

Os usuários válidos encontrados são adicionados ao arquivo `wordlists/users.txt`.

#### Etapa B — Execução do Password Spraying com Medusa
Testamos uma senha comum por vez contra toda a lista de usuários usando o módulo `smbnt`:

```bash
medusa -h 192.168.56.102 \
       -U wordlists/users.txt \
       -p "msfadmin" \
       -M smbnt \
       -t 2
```

*(Para testar múltiplas senhas em rodadas controladas com `spraying_passwords.txt`, utilize o script `./scripts/02_medusa_attacks.sh 192.168.56.102`.)*

#### Validação do acesso
Com uma credencial SMB válida, verificamos os compartilhamentos acessíveis usando `smbclient`:

```bash
smbclient -L //192.168.56.102 -U msfadmin
```

---

## 4. Medidas de Mitigação e Recomendações de Segurança

A tabela abaixo resume as vulnerabilidades observadas nos testes e as contramedidas recomendadas para ambientes reais:

| Vetor / Serviço | Vulnerabilidade Explorada | Medidas de Mitigação Recomendadas |
| :--- | :--- | :--- |
| **Geral (Credenciais)** | Senhas fracas, previsíveis ou padrão de fábrica | Implementar política de senhas fortes (comprimento mínimo, complexidade, bloqueio de senhas vazadas) e **MFA (Autenticação Multifator)**. |
| **FTP (Porta 21)** | Ausência de limite de tentativas e tráfego em texto claro | Substituir FTP por **SFTP** ou **FTPS**; usar **Fail2ban** para bloquear IPs após falhas consecutivas; desativar contas padrão/anônimas. |
| **Aplicação Web (DVWA)** | Ausência de *rate limiting*, CAPTCHA ou tokens anti-CSRF | Aplicar **Rate Limiting** por IP/conta, atraso progressivo (*exponential backoff*), proteção anti-CSRF, **WAF** e uso de **CAPTCHA** após falhas. |
| **SMB (Portas 139/445)** | Enumeração de usuários exposta e ausência de bloqueio por tentativas | Desabilitar SMBv1; restringir enumeração anônima (`restrict anonymous`); configurar política de **Account Lockout**; segmentar rede e restringir porta 445 via firewall. |
| **Monitoramento** | Falta de detecção de múltiplas falhas de autenticação | Centralizar logs em um **SIEM** e criar alertas para picos de falha de login (`4625` no Windows, `/var/log/auth.log` ou logs Samba/Apache no Linux). |

---

## 5. Como Organizar Suas Evidências e Entregar na DIO

1. Execute os testes no seu laboratório VirtualBox e salve capturas de tela relevantes na pasta `images/` (ex.: `01_nmap_scan.png`, `02_medusa_ftp.png`, `03_medusa_dvwa.png`, `04_smb_spraying.png`).
2. Referencie as imagens neste `README.md` usando Markdown:
   ```markdown
   ![Resultado do Medusa no FTP](images/02_medusa_ftp.png)
   ```
3. Inicialize o Git, faça o commit e envie para um repositório público no seu GitHub:
   ```bash
   git init
   git add .
   git commit -m "docs: adiciona projeto de laboratorio brute force com Kali Linux e Medusa"
   git branch -M main
   git remote add origin https://github.com/SEU_USUARIO/dio-brute-force-medusa.git
   git push -u origin main
   ```
4. Copie a URL do repositório público no GitHub e envie na plataforma da DIO pelo botão **"Entregar Projeto"**.

---

## Referências

- [Kali Linux – Site Oficial](https://www.kali.org/)
- [Medusa – Documentação Oficial](http://www.foofus.net/jmk/medusa/medusa.html)
- [DVWA – Damn Vulnerable Web Application](http://www.dvwa.co.uk/)
- [Nmap – Manual Oficial](https://nmap.org/book/)
- [Documentação do GitHub](https://docs.github.com/)
