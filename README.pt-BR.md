<p align="center">
  <img src="MacGenuity/Resources/AppIcon.png" width="104" height="104" alt="">
</p>
<h1 align="center">MacGenuity</h1>
<p align="center"><a href="README.md" lang="en">English</a> · <a href="README.de.md" lang="de">Deutsch</a> · <a href="README.fr.md" lang="fr">Français</a> · <strong>Português (Brasil)</strong> · <a href="README.ru.md" lang="ru">Русский</a></p>
<p align="center"><strong>Controle seus dispositivos HyperX pela barra de menus do Mac.</strong></p>
<p align="center">Consulte a bateria, o DPI e a iluminação do mouse de relance. Controle o microfone e configure os dispositivos compatíveis nos ajustes.</p>
<p align="center">
  <a href="https://github.com/loujessler/MacGenuity/releases/latest"><img src="https://img.shields.io/badge/Baixar_para_macOS-A71933?style=for-the-badge&amp;logo=apple&amp;logoColor=white" alt="Baixar MacGenuity para macOS"></a>
</p>
<p align="center">macOS 13 ou posterior · Apple Silicon e Intel</p>
<p align="center">
  <a href="#instalação">Instalação</a> ·
  <a href="#dispositivos-compatíveis">Dispositivos compatíveis</a> ·
  <a href="CHANGELOG.md">Notas da versão</a>
</p>

![MacGenuity nos modos escuro e claro, mostrando um Pulsefire Haste Wireless carregando por USB e um SoloCast silenciado.](docs/menu-preview.png)

<p align="center"><sub>MacGenuity 1.1.2</sub></p>

## Recursos

- **Saiba quando recarregar.** O anel na barra de menus indica a porcentagem da bateria e se ela está carregando. Nos ajustes, é possível ativar alertas de bateria fraca e consultar até dez horas de histórico. Quando o mouse entra em repouso, a última leitura fica visível por até duas horas.
- **Ajuste o mouse.** No Pulsefire Haste Wireless original, o menu mostra o DPI ativo e a iluminação da roda. Nos ajustes, você pode editar cinco níveis de DPI, salvar predefinições de iluminação e reatribuir os botões compatíveis.
- **Ajuste a rolagem.** Em **Ajustes → Geral → Roda do mouse**, ajuste a velocidade de 0,5× a 3×, ative a rolagem suave ou inverta a direção. A integração com [SmoothWheel](https://github.com/AntonMazur/SmoothWheel) requer permissão de Acessibilidade. Ela funciona com todas as rodas convencionais sem alterar os gestos do trackpad.
- **Gerencie o microfone.** Veja se o microfone está silenciado ou definido como entrada padrão. Ajuste o nível de entrada nos modelos compatíveis e controle o mudo de hardware em algumas revisões do SoloCast. O QuadCast 2 S também tem um editor de iluminação por LED. Use as setas para selecionar um LED e a barra de espaço para pintá-lo.

## Instalação

1. Baixe o DMG universal. [Versão estável mais recente](https://github.com/loujessler/MacGenuity/releases/latest)
2. Abra o DMG, arraste **MacGenuity** para **Aplicativos** e abra o app.
3. Clique no ícone do MacGenuity ou no anel de bateria na barra de menus. Abra **Ajustes → Dispositivos** para configurar um dispositivo conectado. Para sair, clique no ícone com o botão direito ou com a tecla Control pressionada e escolha **Encerrar o MacGenuity**.

Abra **Ajustes → Geral → Idioma** para escolher o idioma do MacGenuity. Selecione **Padrão do sistema** para seguir o idioma do macOS. Clique em **Reiniciar para mudar o idioma** para aplicar agora ou aguarde a próxima vez que abrir o app.

Em **Ajustes → Geral → Tema**, escolha o tema claro, o escuro ou a aparência do macOS.

Para atualizar, escolha **Mais → Buscar atualizações…** na barra de menus ou **Ajustes → Geral → Buscar atualizações…**. O Sparkle verifica as assinaturas do feed e do arquivo baixado. Em **Geral**, você também pode ativar a busca e a instalação automáticas. Versões anteriores à 0.4.0 precisam de uma atualização inicial pelo DMG.

<details>
<summary>Primeira execução e permissões</summary>

As versões públicas usam assinatura ad hoc. Baixe o DMG e o arquivo `SHA256SUMS` da mesma versão e execute `shasum -a 256 -c SHA256SUMS` na pasta de downloads. Se o Gatekeeper bloquear o app verificado, escolha **Ajustes do Sistema → Privacidade e Segurança → Abrir Mesmo Assim** quando o macOS oferecer a opção.

Conceda a permissão de **Monitoramento de Entrada** se o MacGenuity pedir e reinicie o app. Uma atualização com assinatura ad hoc pode exigir uma nova autorização. Use **Já está ativado?** na janela de permissão para redefinir uma entrada antiga. O app usa USB HID para ler e configurar os periféricos compatíveis e CoreAudio para acessar os controles do microfone.

</details>

## Dispositivos compatíveis

| Dispositivo | Recursos compatíveis |
| --- | --- |
| **Pulsefire Haste Wireless** (PF002) | Bateria e carregamento, níveis de DPI, iluminação da roda, atribuição de botões e versão do firmware. Cabo e receptor sem fio testados no hardware. |
| **Pulsefire Haste 2 Wireless** | Monitoramento da bateria pelo receptor. Os testes de protocolo passaram. A verificação no dispositivo físico está pendente. |
| **SoloCast** | Nível de entrada, taxa de amostragem e estado de entrada padrão. A revisão USB testada permite controlar o mudo de hardware. Outras revisões usam o sensor de toque. |
| **QuadCast 2 S** | Controles de áudio, editor de 108 LEDs, efeitos espaciais, animações personalizadas e restauração da iluminação integrada do microfone. |
| **Outros microfones Cast** | Controles e propriedades que o dispositivo disponibiliza pelo CoreAudio. |
| **Outros mouses Pulsefire** | Compatibilidade variável por modelo, por meio do perfil genérico NGENUITY. |

<details>
<summary>Controles do Pulsefire Haste Wireless</summary>

O MacGenuity usa o ID interno para reconhecer o mesmo mouse pelo receptor (`03F0:028E`) e pelo cabo USB (`03F0:048E`). Os ajustes exibem uma única linha com a conexão ativa. No menu, consulte o DPI, o estado de carregamento e a cor da roda. Se o receptor indicar repouso, mova o mouse para ativá-lo.

Ajuste a sensibilidade de 200 a 16.000 DPI em passos de 100. A roda oferece os efeitos **Estático**, **Respiração**, **Espectro** e **Dissipar ao clicar**. A prévia em tempo real salva as alterações quando você termina de editar. Reatribua os botões do meio, laterais e de DPI em **Ajustes → Dispositivos → Botões**.

Por padrão, o botão lateral traseiro envia **Mouse4** e o dianteiro envia **Mouse5**. Para restaurar essas funções após usar os atalhos da versão 1.0.1 ou 1.0.2, defina **Botão lateral traseiro** como **Mouse → Voltar** e **Botão lateral dianteiro** como **Mouse → Avançar**. Depois, clique em **Aplicar**.

</details>

<details>
<summary>O SoloCast aparece como silenciado no macOS</summary>

Se um app de chamadas indicar que o SoloCast está mudo mesmo quando as pessoas conseguem ouvir você, procure **Silenciado no macOS** no MacGenuity. Clique em **Ativar som no macOS** para reativar essa entrada no sistema. O controle do mudo de hardware foi verificado no dispositivo USB `03F0:078B`, revisão `4112`.

</details>

## Ajuda

Abra **Mais → Diagnóstico…** para ver as interfaces USB detectadas, os perfis correspondentes e os logs com filtros. Ao relatar um problema, inclua a versão do app, o modelo do dispositivo, o tipo de conexão e o controle ou a leitura que falhou. Os IDs USB do fabricante e do produto aparecem em **Ajustes → Dispositivos → Detalhes do dispositivo** ou em **Diagnóstico**. [Relatar um problema](https://github.com/loujessler/MacGenuity/issues/new)

## Compilar a partir do código-fonte

Instale as ferramentas de linha de comando do Xcode com `xcode-select --install` e execute os comandos a seguir na raiz do repositório.

```bash
./build.sh
open build/MacGenuity.app
```

<details>
<summary>Notas de desenvolvimento, testes e distribuição</summary>

As views SwiftUI observam um `DeviceViewModel` isolado no MainActor. As solicitações HID são executadas no ator do serviço de dispositivos. Os perfis identificam o dispositivo, codificam pacotes e interpretam as respostas. Observadores do CoreAudio acompanham o estado do microfone. O Sparkle cuida das atualizações.

```bash
bash Tests/Regression/run.sh
bash Tests/QuadCast2S/run.sh
swift Tests/Regression/DonationTests.swift
python3 -B Tests/Regression/release_test.py
python3 Tests/Regression/installer_test.py
python3 Tests/Regression/relaunch_test.py
python3 Tests/Regression/relaunch_test.py --reset
```

### TCC e assinatura de código

Use uma identidade de desenvolvimento estável para manter as permissões de privacidade do macOS entre compilações. O `build.sh` prioriza `HYPERX_SIGN_IDENTITY`, depois uma identidade `MacGenuity Dev` e, por fim, uma identidade Apple Development. Na ausência delas, usa assinatura ad hoc.

Para gerar e verificar um DMG universal localmente, execute os comandos abaixo. O `build.sh` recria o diretório `build/` a cada execução.

```bash
HYPERX_UNIVERSAL=1 HYPERX_SIGN_IDENTITY=- HYPERX_ALLOW_DEBUG=0 ./build.sh
bash tools/package-dmg.sh
```

Para publicar uma versão estável, incremente a versão pública e o número interno da compilação, atualize o histórico de mudanças e marque o commit com a tag `vX.Y.Z`. A CI testa as compilações para Apple Silicon e Intel e publica o DMG, a soma de verificação e o feed do Sparkle assinado com Ed25519. [Fluxo de publicação](.github/workflows/ci.yml)

O log fica em `~/Library/Logs/MacGenuity/MacGenuity.log` e é rotacionado ao atingir 5 MB.

**Referências dos protocolos**

- Haste Wireless original. [Capturas USB](https://github.com/evan-razzaque/open-pulsefire-haste/tree/294f7f0edf6d8f4e1db668d08a85828c452c9f69/captures) · [Protocolo PF002](https://raw.githubusercontent.com/okms/haste-control/472226f96dfc50ecc81f3657b615cea109651f1a/docs/PROTOCOL.md)
- Relatórios de bateria do Haste 2 Wireless. [Cliente Linux](https://raw.githubusercontent.com/Tammo0987/hyperx-battery/2cac0deb57efd5979a76d89394929484d612848b/src/device.rs) · [Cliente multiplataforma](https://raw.githubusercontent.com/vitaliishchudlo/haste2-battery-status/production/src/haste2_battery/protocol.py)
- Descritores capturados do QuadCast 2 S e geometria LampArray. [Notas do protocolo](docs/quadcast-2s-protocol.md)
- Referências do OpenRGB para quem trabalha com teclados Alloy e com os mousepads Fury Ultra e Pulsefire Mat. [Alloy Origins Core](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXKeyboardController/HyperXAlloyOriginsCoreController) · [Mousepads HyperX](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXMousematController)

</details>

## Sobre o projeto

O MacGenuity é um projeto independente de código aberto sob a licença MIT. Contribuições são bem-vindas, especialmente perfis testados em dispositivos físicos. [Contribua](CONTRIBUTING.md) · [Crie um perfil](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md) · [Apoie o desenvolvimento](https://loujessler.github.io/MacGenuity/) · [Licença](LICENSE)
