import ddf.minim.*;
boolean confirmedSilentGlobal = false;
// ----------------------------------------------------------
// STATE + START SCREEN
boolean showStart = true;
float fade = 0;

float btnX, btnY, btnW = 260, btnH = 70;

// TITLE SCREEN BACKGROUND
float waveTime = 0;
// ----------------------------------------------------------
// AUDIO
Minim minim;
AudioInput mic;

// ----------------------------------------------------------
// FISH (BOIDS)
ArrayList<Fish> school = new ArrayList<Fish>();
float volume = 0;
int maxFish = 50;  // max for responsiveness

float silenceThreshold = 0.015;   // detects real silence


// ----------------------------------------------------------
// MULTIPLE FISH IMAGES
ArrayList<PImage> fishImages = new ArrayList<PImage>();

// ----------------------------------------------------------
// SETUP
void setup() {
  size(900, 600);

  minim = new Minim(this);
  mic = minim.getLineIn(Minim.MONO, 1024);

  // LOAD FISH IMAGES
  String[] fishFiles = {
    "fishpic.png",
    "tropicalfish.png",
    "blowfishpic.png",
  };

  for (String f : fishFiles) {
    PImage img = loadImage(f);
    if (img != null) {
      fishImages.add(img);
      println("Loaded fish: " + f);
    } else {
      println("Could NOT load: " + f);
    }
  }

  if (fishImages.size() == 0) {
    println("WARNING: No fish images found — using fallback shapes.");
  }

  btnX = width/2 - btnW/2;
  btnY = height/2 + 50;
}

// ----------------------------------------------------------
// START SCREEN CLICK
void mousePressed() {
  if (showStart) {
    if (mouseX > btnX && mouseX < btnX + btnW &&
        mouseY > btnY && mouseY < btnY + btnH) {
      showStart = false;
    }
  }
}
void keyPressed() {
  // Restart experience when pressing 'r'
  if (key == 'r' || key == 'R') {
    restartExperience();
    return;
  }
 
  if (showStart) {
    showStart = false;
    fade = 255;
  }
}

void restartExperience() {
  showStart = false;     // Stay in the experience, do NOT show title
  fade = 0;              // Prevent leftover black block
  school.clear();        // Reset fish
  silenceFrames = 0;     // Reset silence logic
  confirmedSilentGlobal = false;

  // Also reset any pending mouse or key presses
  key = 0;
}

// ----------------------------------------------------------
// DRAW LOOP
void draw() {
  println(mic.mix.level());
  
  if (showStart) {
    drawStart();
    return;
  }

  background(173, 216, 230);

  updateMic();
  updateSchooling();
  renderFish();
}
void drawWaterGradient() {
  waveTime += 0.01;

  for (int y = 0; y < height; y++) {
    float n = noise(waveTime, y * 0.005);
    float b = map(n, 0, 1, 60, 100);

    stroke(20, 60, 90 + b);
    line(0, y, width, y);
  }
}

// ----------------------------------------------------------
// START SCREEN
void drawStart() {

  background(20, 40, 70);
  fill(255);
  textAlign(CENTER);
  textSize(60);
  text("School of Sound", width/2, height/2 - 40);
  
  boolean hovering = (mouseX > btnX && mouseX < btnX + btnW &&
                      mouseY > btnY && mouseY < btnY + btnH);
                      
  noStroke();
  if (hovering) {
    fill(255, 200);
  }else {
    fill(255, 150);
  }
  
  float scaleAmt = hovering ? 1.05 : 1.0;
  pushMatrix();
  translate(btnX + btnW/2, btnY + btnH/2);
  scale(scaleAmt);
  rectMode(CENTER);
  rect(0, 0, btnW, btnH, 18);
  popMatrix();
  
  
  textAlign(CENTER, CENTER);
  textSize(22);

  if (hovering) fill(30); else fill(0);
  text("Press any key to begin", btnX + btnW/2, btnY + btnH/2);


  if (showStart) {
  fill(0, fade);
  rect(0, 0, width, height);
}
}
// ----------------------------------------------------------
// MIC DRIVES FISH COUNT  (FINAL VERSION WITH SILENCE LOGIC)
// ----------------------------------------------------------

// Silence detection controls
float silenceFrames = 0;            // how many frames silence lasts
int requiredSilentFrames = 8;       // must be silent for 8 frames for stability

void updateMic() {

  float raw = mic.mix.level();  
  // TRUE if below noise floor
  boolean isSilent = (raw < silenceThreshold);

  println("raw:", raw, " silent:", isSilent, " silentFrames:", silenceFrames);

  // --- Silence frame buffer (prevents false activations) ---
  if (isSilent) {
    silenceFrames++;
  } else {
    silenceFrames = 0;
  }
  
  boolean confirmedSilent = (silenceFrames >= requiredSilentFrames);
  confirmedSilentGlobal = confirmedSilent;

  // ------------------------------------------------------
  // FINAL LOGIC — IF confirmed silent → no fish
  // ------------------------------------------------------
  int target = 0;   // <-- IMPORTANT FIX

  if (confirmedSilent) {
  // Don't clear instantly
    for (Fish f : school) {
      f.birthOpacity -= f.fadeSpeed;  // fade out smoother
  }
  // Remove fully faded fish
  school.removeIf(f -> f.birthOpacity <= 0);

  return;  // skip spawning for this frame
}
  target = int(map(raw, silenceThreshold, 0.2, 2, maxFish));
  target = constrain(target, 0, maxFish);
  
  // ------------------------------------------------------
  // ADJUST FISH COUNT
  // ------------------------------------------------------
  int diff = target - school.size();

  // --- ADD FISH SMOOTHLY ---
  if (diff > 0) {
    int addCount = min(diff, 1);  // 1 per frame
    for (int i = 0; i < addCount; i++) {

      Fish f = new Fish();

      // match velocity of school on entry
      if (school.size() > 0) {
        PVector avgVel = new PVector();
        for (Fish s : school) avgVel.add(s.vel);
        avgVel.div(school.size());
        avgVel.add(PVector.random2D().mult(0.5));
        f.vel = avgVel;
      }

      f.birthOpacity = 0;
      school.add(f);
    }
  }

  // --- REMOVE FISH SMOOTHLY ---
  else if (diff < 0) {
    int removeCount = min(-diff, 1);
    for (int i = 0; i < removeCount; i++) {
      Fish f = school.get(school.size() - 1);
      f.birthOpacity -= f.fadeSpeed;
      if (f.birthOpacity <= 0) school.remove(f);
    }
  }
}
                                                                                          
// ----------------------------------------------------------
// UPDATE FISH (BOIDS)
void updateSchooling() {
  for (Fish f : school) {
    f.flock(school);
    f.update();
    f.fadeAtEdges();
  }
}

void renderFish() {
  for (Fish f : school) f.show();
}

// =====================================================================
// FISH CLASS
// =====================================================================
class Fish {

  PVector pos, vel, acc;
  PImage myImage;

  float maxSpeed = 2.4;
  float maxForce = 0.05;

  float birthOpacity = 0;
  float fadeSpeed = 12;
  float exitFade = 255;

  Fish() {
    spawnAtEdge();
    acc = new PVector();

    if (fishImages.size() > 0)
      myImage = fishImages.get(int(random(fishImages.size())));
    else
      myImage = null;
  }

  void spawnAtEdge() {
    int side = int(random(4));
    if (side == 0) pos = new PVector(random(width), -20);
    else if (side == 1) pos = new PVector(random(width), height + 20);
    else if (side == 2) pos = new PVector(-20, random(height));
    else pos = new PVector(width + 20, random(height));

    vel = new PVector(random(1, 3), random(-0.5, 0.5));
    birthOpacity = 0;
    exitFade = 255;
  }

  void update() {
    // FADE-IN
    if (birthOpacity < 255) {
      birthOpacity += fadeSpeed;
      birthOpacity = constrain(birthOpacity, 0, 255);
    }

    // RANDOM WIGGLE FOR NATURAL MOVEMENT
    vel.x += random(-0.05, 0.05);
    vel.y += random(-0.03, 0.03);

    vel.add(acc);
    vel.limit(maxSpeed);
    pos.add(vel);

    acc.mult(0);
  }

  void applyForce(PVector f) {
    acc.add(f);
  }

  void flock(ArrayList<Fish> fish) {
    PVector alignment = align(fish);
    PVector cohesion = cohere(fish);
    PVector separation = separate(fish);

    alignment.mult(1.0);
    cohesion.mult(0.2); // reduced to prevent clumping
    separation.mult(2.0);

    applyForce(alignment);
    applyForce(cohesion);
    applyForce(separation);

    // small constant push rightward
    applyForce(new PVector(0.01, 0));
  }

  PVector align(ArrayList<Fish> fish) {
    float neighDist = 80;
    PVector sum = new PVector();
    int count = 0;
    for (Fish other : fish) {
      float d = PVector.dist(pos, other.pos);
      if (other != this && d < neighDist) {
        sum.add(other.vel);
        count++;
      }
    }
    if (count > 0) {
      sum.div(count);
      sum.setMag(maxSpeed);
      PVector steer = PVector.sub(sum, vel);
      steer.limit(maxForce);
      return steer;
    }
    return new PVector();
  }

  PVector cohere(ArrayList<Fish> fish) {
    float neighDist = 100;
    PVector sum = new PVector();
    int count = 0;
    for (Fish other : fish) {
      float d = PVector.dist(pos, other.pos);
      if (other != this && d < neighDist) {
        sum.add(other.pos);
        count++;
      }
    }
    if (count > 0) {
      sum.div(count);
      return seek(sum).mult(0.5);
    }
    return new PVector();
  }

  PVector separate(ArrayList<Fish> fish) {
    float desired = 50;
    PVector steer = new PVector();
    int count = 0;
    for (Fish other : fish) {
      float d = PVector.dist(pos, other.pos);
      if (other != this && d < desired) {
        PVector diff = PVector.sub(pos, other.pos);
        diff.normalize();
        diff.div(d);
        steer.add(diff);
        count++;
      }
    }
    if (count > 0) steer.div(count);
    if (steer.mag() > 0) {
      steer.setMag(maxSpeed);
      steer.sub(vel);
      steer.limit(maxForce * 1.5);
    }
    return steer;
  }

  PVector seek(PVector target) {
    PVector desired = PVector.sub(target, pos);
    desired.setMag(maxSpeed);
    PVector steer = PVector.sub(desired, vel);
    steer.limit(maxForce);
    return steer;
  }

  void fadeAtEdges() {
    float fadeZone = 80;
    exitFade = 255;

    if (pos.x > width - fadeZone) exitFade = map(pos.x, width - fadeZone, width, 255, 0);
    if (pos.x < fadeZone) exitFade = map(pos.x, 0, fadeZone, 0, 255);
    if (pos.y > height - fadeZone) exitFade = map(pos.y, height - fadeZone, height, 255, 0);
    if (pos.y < fadeZone) exitFade = map(pos.y, 0, fadeZone, 0, 255);

    if (exitFade <= 0) {
    if (!confirmedSilentGlobal) {   // only respawn if sound is active
      spawnAtEdge();
    }
  }
  }


class Silhouette {
  PVector pos, vel;
  float size;
  float opacity;

  Silhouette() {
    pos = new PVector(random(width), random(height));
    vel = new PVector(random(0.2, 0.6), random(-0.2, 0.2));
    size = random(40, 80);
    opacity = random(40, 90);
  }

  void update() {
    pos.add(vel);

    if (pos.x > width + size) {
      pos.x = -size;
      pos.y = random(height);
    }
  }

  void show() {
    noStroke();
    fill(255, opacity);
    ellipse(pos.x, pos.y, size * 1.6, size * 0.8);
  }
}

  void show() {
    pushMatrix();
    translate(pos.x, pos.y);

    float alpha = constrain(min(birthOpacity, exitFade), 0, 255);

    if (myImage != null) {
      tint(255, alpha);
      imageMode(CENTER);
      if (vel.x < 0) {
        pushMatrix();
        scale(-1, 1);
        image(myImage, 0, 0, 40, 40);
        popMatrix();
      } else {
        image(myImage, 0, 0, 40, 40);
      }
      noTint();
    } else {
      noStroke();
      fill(0, alpha);
      ellipse(0, 0, 28, 14);
    }

    popMatrix();
  }
}
