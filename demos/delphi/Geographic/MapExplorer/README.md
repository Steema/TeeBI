# Explorador de mapes TeeChart

Obriu MapExplorer.dproj amb Delphi VCL i la versió de TeeChart Pro que conté wmSpainMunicipalities i wmPolandMunicipalities. Si treballeu amb els fonts, regenereu les unitats amb el TeeRecompile actualitzat i afegiu el directori VCL generat als camins de cerca, includes i recursos. Afegiu també VCL\TeeWorld al camí de recursos (-R). Els mapes van incrustats a l’executable. No cal instal·lar TeeBI ni configurar cap magatzem per executar aquest visor.

* El visor s’obre a World. Els països amb mapa propi es mostren en blau i tenen una fletxa a la llista. Els grisos no disposen de mapa propi. Activeu «Només països amb mapa» per filtrar la llista.
* Feu doble clic al país o a la fila per obrir el seu mapa principal. El desplegable i la cerca de mapes queden limitats als nivells del país. «Torna al món» recupera World i la galeria completa. «Contorns» controla la visibilitat del llapis de la sèrie i conserva la selecció en canviar de mapa.
* Trieu el mapa al desplegable. La llista es construeix a partir de TWorldMap i els títols de la galeria.
* Escriviu un nom o un codi. La coincidència exacta té prioritat. Les fletxes permeten recórrer les coincidències de la llista.
* Feu clic en un polígon o en una fila. El color taronja identifica totes les parts de l’entitat. La barra inferior mostra el codi, l’índex de la figura principal i el nombre de parts.
* Arrossegueu d’esquerra a dreta per ampliar i feu servir el botó de restabliment per recuperar la vista inicial.

La divisió territorial segueix la versió de Geo de TeeBI. Els districtes de l’Índia tenen cobertura parcial. Rússia inclou 83 subjectes, sense Crimea ni Sebastòpol. Els Països Baixos inclouen les 12 províncies europees. Per distingir noms repetits, utilitzeu el codi.

Conserveu TeeRegionalMaps.md amb les distribucions. El fitxer conté les fonts i els avisos de les capes regionals.

## Filtres i eines

* Cal la versió de TeeChart que inclou wmEU27 i wmG20Countries. Filtreu el desplegable pel nom del mapa o pel codi de la capa regional. Esborreu el filtre per tornar a tots els mapes.
* La cerca ignora majúscules i accents. «Girones» troba «Gironès». Al mapa mundial i als grups de països podeu buscar Espanya per ES, ESP o 724.
* Feu doble clic en una fila o premeu Amplia per emmarcar totes les parts de l’entitat. Copia envia el nom i els codis al porta-retalls. CSV desa les files filtrades en UTF-8. Importeu els codis com a text per conservar els zeros inicials.
* European Union (EU-27) és la UE actual. Les vistes Europe 15 i Europe 28 continuen disponibles. Els grups mostren països membres i reutilitzen TeeWorld.

## Comprovacions

Compileu MapExplorerChecks.dpr amb els mateixos camins que MapExplorer. La prova dibuixa la galeria, comprova els grups i simula clics per coordenades. A Girona ha de trobar el municipi 170792, el Gironès 20 i la vegueria de Girona 02. Un error acaba el procés amb un codi diferent de zero.
