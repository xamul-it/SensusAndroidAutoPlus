# Radio Lab — scheda delle prove in auto

Stato: codice sperimentale; compilazione e installazione non ancora effettuate.
Non installare finché non sono verificati gli ID e il pacchetto non è validato.
Eseguire a veicolo fermo. L'originale e Radio Lab non devono girare insieme.

## Prima di partire

Annota data, versione Homebrew, versione Android Auto+ ufficiale e telefono.
Annota la sorgente radio, se il navigatore Volvo sta seguendo una destinazione,
e cosa mostra l'HUD. L'HUD va osservato direttamente: il log non lo prova.
Verifica che l'ID provvisorio 0x000000E9 e il part number 99535056AA non siano
occupati; non confermarli liberi soltanto perché Homebrew non mostra un errore.

## 1. Riferimento con app ufficiale

Con DAB e percorso Volvo attivi, annota HUD e indicazioni Volvo. Apri Android
Auto+ ufficiale, imposta un percorso Waze/Maps e osserva se DAB prosegue,
se l'app resta visibile, cosa accade a navigatore Volvo e HUD e se si sentono
le indicazioni. Ripeti con FM. Riporta cosa succede dopo aver riselezionato DAB.

## 2. Avvio della variante Lab

Dopo installazione verificata, apri la scheda Audio. Registra priorità manifest,
priorità Sensus e confronto. Attendi che il valore Sensus sia disponibile.
Se risulta MISMATCH o sconosciuto, annotalo e non attribuire il comportamento
alla modalità prevista. 2 indica navigatore e 3 telefono. Chiudi e riapri e
annota se cambiano; un riavvio più profondo dell'unità si considera solo se
necessario. La configurazione della priorità oggi richiede una build diversa;
non è ancora modificabile dall'interfaccia.

## 3. Navigazione e radio

La categoria si imposta solo creando una build: 0 navigazione, 1 multimedia,
2 telefono, 3 altro. La scheda Audio riporta categoria nel manifest e valore
fornito da Sensus all'avvio, con avviso in caso di disallineamento. Annotare
anche se il valore non è disponibile o non sembra attendibile. Iniziare con
categoria 3; per ogni altra categoria provare prima visibilità, navigatore Volvo
e HUD. Categoria e priorità audio sono parametri diversi: registra entrambi.

Per ogni priorità effettivamente letta da Sensus (2 e 3), ripeti la tabella con
FM e DAB, con Guidance over radio attiva e disattiva:

| Categoria manifest/Sensus | Priorità manifest/Sensus | Sorgente | Guidance | Schermo Lab visibile? | Radio continua? | Voce Waze/Maps? | Radio si abbassa e torna? | Volvo e HUD ancora attivi? |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
|  |  |  |  |  |  |  |  |  |

Attendi un'indicazione reale o usa una simulazione offerta dal navigatore;
annota anche ritardi, interruzioni permanenti e ripristino dopo la frase.
La funzione off disabilita la richiesta del canale secondario per le nuove
richieste vocali, non è una garanzia di silenzio immediato per audio già attivo.

## 4. Telefono, microfono e cambio sorgente

Per le due priorità Sensus, con Guidance attiva e DAB poi FM, prova una chiamata
in entrata e una in uscita; annota chi sente chi, altoparlanti, radio durante e
dopo la chiamata, HUD e ripristino. Prova anche l'assistente e il microfono.
Le chiamate potrebbero essere instradate separatamente dal telefono via Bluetooth:
annota se l'interfaccia chiamata è quella di Sensus o Android Auto. Ripeti con
mappa sul quadro strumenti disattivata e attivata, annotando HUD e navigatore
Volvo. Non serve provare musica: questa variante la rifiuta intenzionalmente;
annotare se il tentativo interrompe comunque la radio.

## 5. Raccogliere i risultati

Per ogni prova registra le righe `[sound]`, `[mic]` e `[aa]` insieme all'orario:
priorità manifest e Sensus, focus richiesto, concessione/rilascio dell'uscita e
apertura dell'uscita audio. I log della variante sono in
`\HDD3\homebrew\logs\AAProdigyRadioLab\view.log`. Verificare con la propria
versione Homebrew come esportarli; non assumere che vengano scritti su USB.
Non pubblicare log prima di aver controllato eventuali dati personali.
