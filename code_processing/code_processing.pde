import processing.serial.Serial;

import java.net.URL;
import java.net.HttpURLConnection;
import java.net.URLEncoder;
import java.io.BufferedReader;
import java.io.InputStreamReader;

// ================== SERIAL CONFIG ==================
processing.serial.Serial arduinoPort;

String[] ports;
int selectedPort = 0;

String connectionMode = "USB";
boolean isConnected = false;

// ================== BLYNK CONFIG ==================
String BLYNK_TOKEN = "xjFQoANkFJyBQ3vMMSs0Os2Ba2tdxYnl";

// Nếu Blynk không cập nhật, thử đổi thành:
// String BLYNK_HOST = "https://sgp1.blynk.cloud";
// String BLYNK_HOST = "https://fra1.blynk.cloud";
String BLYNK_HOST = "https://blynk.cloud";

// V0 = Cars Inside
// V1 = Max Slots
// V2 = Set Max Slots
// V3 = Status

// ================== SYSTEM DATA ==================
int currentCars = 0;
int maxSlots = 20;
int emptySlots = 20;

String statusText = "AVAILABLE";
String gateText = "CLOSE";
String lastLine = "";

int lastRequestedMaxFromBlynk = -9999;

int lastSentCars = -9999;
int lastSentMax = -9999;
String lastSentStatus = "";

long lastBlynkUpdate = 0;
long lastBlynkPoll = 0;

int blynkUpdateInterval = 2000;
int blynkPollInterval = 2500;

String lastBlynkMessage = "Blynk not updated yet";

// ================== BUTTON STRUCT ==================
class Button {
  int x, y, w, h;
  String label;

  Button(int x, int y, int w, int h, String label) {
    this.x = x;
    this.y = y;
    this.w = w;
    this.h = h;
    this.label = label;
  }

  boolean isHover() {
    return mouseX >= x && mouseX <= x + w && mouseY >= y && mouseY <= y + h;
  }

  boolean isClicked() {
    return isHover();
  }

  void drawButton(boolean active) {
    if (active) {
      fill(120, 180, 255);
    } else if (isHover()) {
      fill(220);
    } else {
      fill(235);
    }

    stroke(120);
    rect(x, y, w, h, 8);

    fill(20);
    textAlign(CENTER, CENTER);
    textSize(14);
    text(label, x + w / 2, y + h / 2);
    textAlign(LEFT, TOP);
  }
}

// ================== BUTTONS ==================
Button btnComPrev;
Button btnComNext;
Button btnRefresh;
Button btnUSB;
Button btnBT;
Button btnConnect;
Button btnDisconnect;
Button btnGetData;
Button btnForceBlynk;

// ================== SETUP ==================
void setup() {
  size(1100, 700);
  frameRate(30);

  loadPorts();

  btnComPrev = new Button(50, 205, 80, 35, "COM <");
  btnComNext = new Button(140, 205, 80, 35, "COM >");
  btnRefresh = new Button(230, 205, 100, 35, "Refresh");

  btnUSB = new Button(50, 285, 120, 35, "USB");
  btnBT = new Button(180, 285, 120, 35, "Bluetooth");

  btnConnect = new Button(50, 340, 120, 38, "Connect");
  btnDisconnect = new Button(180, 340, 120, 38, "Disconnect");

  btnGetData = new Button(50, 395, 120, 35, "Get Data");
  btnForceBlynk = new Button(180, 395, 150, 35, "Update Blynk");
}

// ================== DRAW ==================
void draw() {
  background(245);

  drawHeader();
  drawConnectionPanel();
  drawDataPanel();
  drawParkingSimulation();
  drawLogPanel();

  if (millis() - lastBlynkUpdate >= blynkUpdateInterval) {
    updateBlynkIfNeeded();
    lastBlynkUpdate = millis();
  }

  if (millis() - lastBlynkPoll >= blynkPollInterval) {
    readSetMaxFromBlynk();
    lastBlynkPoll = millis();
  }
}

// ================== UI DRAW ==================
void drawHeader() {
  fill(30);
  textSize(30);
  textAlign(LEFT, TOP);
  text("SMART PARKING SYSTEM", 30, 20);

  textSize(16);
  text("Arduino Uno + SRF05 + HC-05 + Processing + Blynk Cloud", 30, 60);
}

void drawConnectionPanel() {
  fill(255);
  stroke(180);
  rect(30, 105, 330, 350, 10);

  fill(30);
  textSize(20);
  text("Connection Control", 50, 125);

  textSize(15);
  text("Mode: " + connectionMode, 50, 160);
  text("Status: " + (isConnected ? "CONNECTED" : "DISCONNECTED"), 50, 182);

  text("Selected COM:", 50, 250);

  if (ports.length == 0) {
    text("No COM port found", 50, 270);
  } else {
    text(selectedPort + " - " + ports[selectedPort], 50, 270);
  }

  btnComPrev.drawButton(false);
  btnComNext.drawButton(false);
  btnRefresh.drawButton(false);

  btnUSB.drawButton(connectionMode.equals("USB"));
  btnBT.drawButton(connectionMode.equals("BLUETOOTH"));

  btnConnect.drawButton(isConnected);
  btnDisconnect.drawButton(false);

  btnGetData.drawButton(false);
  btnForceBlynk.drawButton(false);

  fill(80);
  textSize(13);
  text("Tip: Dong Serial Monitor truoc khi Connect.", 50, 435);
}

void drawDataPanel() {
  fill(255);
  stroke(180);
  rect(390, 105, 680, 180, 10);

  fill(30);
  textSize(20);
  text("System Data", 410, 125);

  textSize(24);
  text("Cars Inside: " + currentCars, 410, 165);
  text("Max Slots: " + maxSlots, 410, 205);
  text("Empty Slots: " + emptySlots, 410, 245);

  textSize(18);
  text("Status: " + statusText, 720, 165);
  text("Gate: " + gateText, 720, 200);

  textSize(13);
  text("Blynk: " + lastBlynkMessage, 720, 235);
}

void drawParkingSimulation() {
  fill(255);
  stroke(180);
  rect(390, 310, 680, 300, 10);

  fill(30);
  textSize(20);
  text("Parking Simulation", 410, 330);

  int displaySlots = maxSlots;

  if (displaySlots > 20) {
    displaySlots = 20;
  }

  int startX = 420;
  int startY = 370;
  int slotW = 58;
  int slotH = 48;
  int gap = 8;

  for (int i = 0; i < displaySlots; i++) {
    int row = i / 10;
    int col = i % 10;

    int x = startX + col * (slotW + gap);
    int y = startY + row * (slotH + 42);

    if (i < currentCars) {
      fill(120, 180, 255);
    } else {
      fill(235);
    }

    stroke(90);
    rect(x, y, slotW, slotH, 8);

    fill(30);
    textSize(12);
    textAlign(CENTER, CENTER);

    if (i < currentCars) {
      text("CAR", x + slotW / 2, y + slotH / 2);
    } else {
      text("EMPTY", x + slotW / 2, y + slotH / 2);
    }

    textAlign(LEFT, TOP);
  }

  fill(80);
  textSize(14);

  if (maxSlots > 20) {
    text("Dang mo phong 20 o dau tien. Tong so cho hien tai: " + maxSlots, 420, 585);
  }
}

void drawLogPanel() {
  fill(255);
  stroke(180);
  rect(30, 480, 330, 130, 10);

  fill(30);
  textSize(18);
  text("Log", 50, 500);

  textSize(13);
  text("Last Serial:", 50, 535);

  String shownLine = lastLine;
  if (shownLine.length() > 38) {
    shownLine = shownLine.substring(0, 38) + "...";
  }

  text(shownLine, 50, 558);

  text("Blynk:", 50, 585);

  String shownBlynk = lastBlynkMessage;
  if (shownBlynk.length() > 38) {
    shownBlynk = shownBlynk.substring(0, 38) + "...";
  }

  text(shownBlynk, 50, 608);
}

// ================== MOUSE BUTTON CONTROL ==================
void mousePressed() {
  if (btnComPrev.isClicked()) {
    selectPreviousCom();
  }

  else if (btnComNext.isClicked()) {
    selectNextCom();
  }

  else if (btnRefresh.isClicked()) {
    loadPorts();
  }

  else if (btnUSB.isClicked()) {
    connectionMode = "USB";
  }

  else if (btnBT.isClicked()) {
    connectionMode = "BLUETOOTH";
  }

  else if (btnConnect.isClicked()) {
    connectSelectedPort();
  }

  else if (btnDisconnect.isClicked()) {
    disconnectPort();
  }

  else if (btnGetData.isClicked()) {
    sendToArduino("GET_DATA");
  }

  else if (btnForceBlynk.isClicked()) {
    forceBlynkUpdate();
  }
}

// Vẫn giữ phím tắt nếu cần, nhưng không bắt buộc dùng
void keyPressed() {
  if (keyCode == UP) selectPreviousCom();
  if (keyCode == DOWN) selectNextCom();

  if (key == 'u' || key == 'U') connectionMode = "USB";
  if (key == 'b' || key == 'B') connectionMode = "BLUETOOTH";
  if (key == 'c' || key == 'C') connectSelectedPort();
  if (key == 'd' || key == 'D') disconnectPort();
}

// ================== PORT FUNCTIONS ==================
void loadPorts() {
  ports = processing.serial.Serial.list();

  println("Available serial ports:");
  for (int i = 0; i < ports.length; i++) {
    println(i + ": " + ports[i]);
  }

  if (selectedPort >= ports.length) {
    selectedPort = 0;
  }
}

void selectPreviousCom() {
  if (ports.length > 0) {
    selectedPort--;
    if (selectedPort < 0) {
      selectedPort = ports.length - 1;
    }
  }
}

void selectNextCom() {
  if (ports.length > 0) {
    selectedPort++;
    if (selectedPort >= ports.length) {
      selectedPort = 0;
    }
  }
}

// ================== SERIAL CONNECTION ==================
void connectSelectedPort() {
  if (ports.length == 0) {
    println("No serial port available.");
    lastLine = "No COM port available";
    return;
  }

  try {
    if (arduinoPort != null) {
      arduinoPort.stop();
    }

    println("Trying to connect to: " + ports[selectedPort]);

    arduinoPort = new processing.serial.Serial(this, ports[selectedPort], 9600);
    arduinoPort.clear();
    arduinoPort.bufferUntil('\n');

    isConnected = true;

    println("Connected to: " + ports[selectedPort]);
    println("Mode: " + connectionMode);

    delay(1500);
    sendToArduino("GET_DATA");
  }
  catch (Exception e) {
    println("Connection error: " + e.getMessage());
    lastLine = "Connection error: " + e.getMessage();
    isConnected = false;
  }
}

void disconnectPort() {
  if (arduinoPort != null) {
    arduinoPort.stop();
    arduinoPort = null;
  }

  isConnected = false;
  println("Disconnected.");
  lastLine = "Disconnected";
}

void serialEvent(processing.serial.Serial p) {
  String line = p.readStringUntil('\n');

  if (line == null) {
    return;
  }

  line = trim(line);

  if (line.length() == 0) {
    return;
  }

  lastLine = line;

  println("RECEIVED FROM ARDUINO: [" + line + "]");

  parseArduinoData(line);
}

void sendToArduino(String command) {
  if (arduinoPort != null && isConnected) {
    arduinoPort.write(command + "\n");
    println("Send to Arduino: " + command);
  } else {
    println("Cannot send. Arduino is not connected.");
    lastLine = "Arduino not connected";
  }
}

// ================== PARSE ARDUINO DATA ==================
void parseArduinoData(String line) {
  line = trim(line);

  if (line.startsWith("DATA")) {
    String[] parts = split(line, ',');

    for (int i = 0; i < parts.length; i++) {
      String part = trim(parts[i]);

      if (part.startsWith("CAR=")) {
        currentCars = int(part.substring(4));
      } else if (part.startsWith("MAX=")) {
        maxSlots = int(part.substring(4));
      } else if (part.startsWith("EMPTY=")) {
        emptySlots = int(part.substring(6));
      } else if (part.startsWith("STATUS=")) {
        statusText = part.substring(7);
      } else if (part.startsWith("GATE=")) {
        gateText = part.substring(5);
      }
    }

    println("PARSED => CAR=" + currentCars + " MAX=" + maxSlots + " EMPTY=" + emptySlots + " STATUS=" + statusText);

    forceBlynkUpdate();
  }

  else if (line.startsWith("ACK")) {
    println("ACK received: " + line);

    if (line.indexOf("MAX=") >= 0) {
      int idx = line.indexOf("MAX=");
      String value = line.substring(idx + 4);
      value = trim(value);

      maxSlots = int(value);
      emptySlots = maxSlots - currentCars;
      if (emptySlots < 0) {
        emptySlots = 0;
      }

      statusText = "UPDATED";
    } else {
      statusText = "UPDATED";
    }

    forceBlynkUpdate();
  }

  else if (line.startsWith("ERR")) {
    if (line.indexOf("INVALID_MAX") >= 0) {
      statusText = "INVALID_MAX";
    } else if (line.indexOf("PARKING_FULL") >= 0) {
      statusText = "FULL";
    } else if (line.indexOf("NO_CAR_INSIDE") >= 0) {
      statusText = "NO_CAR";
    } else {
      statusText = "ERROR";
    }

    println("ERR received: " + line);
    forceBlynkUpdate();
  }

  else if (line.startsWith("SYSTEM_READY")) {
    statusText = "SYSTEM_READY";
    forceBlynkUpdate();
  }

  else if (line.startsWith("CAR_IN")) {
    println("Car in event.");
  }

  else if (line.startsWith("CAR_OUT")) {
    println("Car out event.");
  }
}

// ================== BLYNK FUNCTIONS ==================
void updateBlynkIfNeeded() {
  boolean changed = false;

  if (currentCars != lastSentCars) {
    changed = true;
  }

  if (maxSlots != lastSentMax) {
    changed = true;
  }

  if (!statusText.equals(lastSentStatus)) {
    changed = true;
  }

  if (!changed) {
    return;
  }

  try {
    updateBlynkPin("V0", str(currentCars));
    delay(100);

    updateBlynkPin("V1", str(maxSlots));
    delay(100);

    updateBlynkPin("V3", statusText);
    delay(100);

    lastBlynkMessage = "Updated V0=" + currentCars + ", V1=" + maxSlots + ", V3=" + statusText;

    lastSentCars = currentCars;
    lastSentMax = maxSlots;
    lastSentStatus = statusText;
  }
  catch (Exception e) {
    println("Blynk update error: " + e.getMessage());
    lastBlynkMessage = "Update error: " + e.getMessage();
  }
}

void updateBlynkPin(String pin, String value) throws Exception {
  String encodedValue = URLEncoder.encode(value, "UTF-8");

  String url = BLYNK_HOST
    + "/external/api/update?token=" + BLYNK_TOKEN
    + "&" + pin + "=" + encodedValue;

  String response = httpGet(url);

  println("BLYNK UPDATE " + pin + " = " + value);
  println("URL: " + url);
  println("RESPONSE: " + response);
}

void readSetMaxFromBlynk() {
  try {
    String url = BLYNK_HOST
      + "/external/api/get?token=" + BLYNK_TOKEN
      + "&V2";

    String response = httpGet(url);
    String cleaned = cleanBlynkValue(response);

    println("BLYNK GET V2 RESPONSE: " + response + " | CLEANED: " + cleaned);

    if (cleaned.length() == 0) {
      return;
    }

    int newMax = int(cleaned);

    if (newMax <= 0) {
      return;
    }

    if (newMax != lastRequestedMaxFromBlynk) {
      lastRequestedMaxFromBlynk = newMax;

      println("New max from Blynk V2: " + newMax);
      lastBlynkMessage = "Received V2=" + newMax;

      sendToArduino("SET_MAX," + newMax);
    }
  }
  catch (Exception e) {
    println("Blynk get error: " + e.getMessage());
    lastBlynkMessage = "Get V2 error: " + e.getMessage();
  }
}

void forceBlynkUpdate() {
  lastSentCars = -9999;
  lastSentMax = -9999;
  lastSentStatus = "__FORCE__";
  updateBlynkIfNeeded();
}

String cleanBlynkValue(String value) {
  value = trim(value);

  if (value.startsWith("HTTP_")) {
    int colonIndex = value.indexOf(":");

    if (colonIndex >= 0 && colonIndex < value.length() - 1) {
      value = value.substring(colonIndex + 1);
    }
  }

  value = value.replace("[", "");
  value = value.replace("]", "");
  value = value.replace("\"", "");

  return trim(value);
}

String httpGet(String urlString) throws Exception {
  URL url = new URL(urlString);
  HttpURLConnection connection = (HttpURLConnection) url.openConnection();

  connection.setRequestMethod("GET");
  connection.setConnectTimeout(7000);
  connection.setReadTimeout(7000);

  int responseCode = connection.getResponseCode();

  BufferedReader reader;

  if (responseCode >= 200 && responseCode < 300) {
    reader = new BufferedReader(new InputStreamReader(connection.getInputStream()));
  } else {
    reader = new BufferedReader(new InputStreamReader(connection.getErrorStream()));
  }

  StringBuilder response = new StringBuilder();
  String line;

  while ((line = reader.readLine()) != null) {
    response.append(line);
  }

  reader.close();
  connection.disconnect();

  return "HTTP_" + responseCode + ":" + response.toString();
}
