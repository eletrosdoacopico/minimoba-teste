# MiniMOBA

Base de um MOBA 2D em Godot 4.3: 3 lanes, minions, torres, bases, herói com joystick virtual, 2 habilidades (Nova e Cura) e um herói inimigo controlado por IA simples. Vence quem destruir a base adversária.

Controles: arraste na metade esquerda da tela para mover, toque em Nova e Cura. O ataque é automático. No PC: WASD, Q e E.

> Aviso: este projeto foi escrito sem poder rodar o Godot no ambiente onde foi gerado. Pode ser preciso ajustar algum detalhe no primeiro build. Se o GitHub mostrar erro, copie a mensagem e peça a correção.

## Compilar sem instalar nada (só com o celular)

1. Crie uma conta grátis em github.com.
2. Crie um repositório novo (pode ser privado) e envie todos os arquivos desta pasta, mantendo a estrutura. Atenção: o arquivo `.gitignore` e a pasta `.github` precisam ir junto.
3. Abra a aba **Actions** do repositório. O workflow "Build Android" roda sozinho a cada envio (ou use "Run workflow").
4. Quando terminar (uns 5 a 10 minutos), abra a execução e baixe o artefato `minimoba-debug-apk`. Descompacte, instale o APK no celular e teste.

## Publicar na Play Store

Custos e regras:

- Conta de desenvolvedor do Google Play: US$ 25, pagamento único.
- Contas pessoais novas precisam de teste fechado com pelo menos 12 testadores por 14 dias antes da produção.
- O primeiro envio do app é feito manualmente no Play Console. Só depois disso a automação por API funciona.

Passos:

1. Troque `com.example.minimoba` por um nome único seu (por exemplo `com.seunome.minimoba`) em `export_presets.cfg` (nos 2 presets) e no workflow `android.yml`.
2. Crie a chave de assinatura (guarde bem, sem ela você não atualiza o app):
   `keytool -genkey -v -keystore release.keystore -alias minimoba -keyalg RSA -keysize 2048 -validity 10000`
3. Converta em base64: `base64 -w0 release.keystore`
4. No GitHub, em Settings > Secrets and variables > Actions, crie:
   - `ANDROID_KEYSTORE_BASE64`: o texto do passo 3
   - `ANDROID_KEYSTORE_ALIAS`: `minimoba`
   - `ANDROID_KEYSTORE_PASSWORD`: a senha escolhida
   - `PLAY_SERVICE_ACCOUNT_JSON` (opcional): JSON da conta de serviço do Play Console, para enviar o AAB automaticamente
5. Com os secrets criados, o workflow também gera o `minimoba.aab`, que é o formato exigido pela Play Store.
6. Aumente `version/code` em `export_presets.cfg` a cada nova versão enviada.

Se não tiver computador, o `keytool` pode ser rodado em um Codespace do GitHub (grátis, no navegador) ou em um app de terminal como o Termux.

## Para evoluir o jogo

- Mais heróis e habilidades, ouro, itens e níveis.
- Selvas, monstros neutros e objetivos.
- Sprites e animações (assets gratuitos em kenney.nl e itch.io).
- Multiplayer: servidor dedicado do Godot (headless) ou Nakama.
