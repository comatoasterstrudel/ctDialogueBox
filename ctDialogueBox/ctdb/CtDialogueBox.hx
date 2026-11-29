package ctDialogueBox.ctdb;

/**
 * this is the actual dialogue box object!! 9/8/25
 */
class CtDialogueBox extends FlxSpriteGroup{
    /**
     * the sprite for the actual box
     */
    public var dialogueBox:FlxSprite;
    
    /**
     * This is the textbox object that actually displays the letters.
     */
    public var textbox:Textbox;
    
    /**
     * the object that holds the dialogue portrait
     */
    public var dialoguePortrait:DialoguePortrait;
    
    /**
     * the box that displays the name of the character speaking!!
     */
    public var nameBox:NameBox;
    
    /**
     * the object that holds the choicer options!!
     */
    public var choicer:Choicer;
    
    /**
     * The sprite that appears when you can confirm the dialogue
     */
    public var confirm:ConfirmSprite;

    /**
     * the array of the dialogue files to play here
     */
    var dialogueFiles:Array<DialogueFile> = [];
    
    /**
     * which dialogue file youre on. 
     */
    var curDialogueFile:Int = 0;
    
    /**
     * which line of the current dialogue file youre on
     */
    public var curLine:Int = 0;
    
    /**
     * if this line is going to autoskip or not
     */
    var autoSkipping:Bool = false;
    
    /**
     * is this line continuing off of a previous line?
     */
    var continuing:Bool = false;
    
    /**
     * the text from the previous line.
     */
    var lastText:String = '';
    
    /**
     * the text for the line currently playing.
     */
    var currentText:String = '';
    
    /**
     * if this is true, you won't be able to advance dialogue
     */
    var busy:Bool = true;
    
    /**
     * the current type of sound this box should be playing on this line
     */
    var currentSoundMode:CurrentSoundMode;
    
    /**
     * the flxsound object for the voiceLine when used
     */
    var voiceLineSound:FlxSound;
    
    /**
     * the array of text sounds that can be played
     */
    var textSounds:Array<FlxSound> = [];
    
    /**
     * the last type of graphic the dialogue box used. this is saved so the box isnt reloading its graphic every line for no reason.
     */
    var lastCurDialogueBoxGraphicType:DialogueBoxGraphicType;

    /**
     * the current type of graphic the dialogue box is using. this is saved so the box isnt reloading its graphic every line for no reason.
     */
    var curDialogueBoxGraphicType:DialogueBoxGraphicType;
    
    /**
     * the last image path used. this is saved so the box isnt reloading its graphic every line for no reason.
     */
    var curDialogueBoxImgPath:String = '';
    
    /**
     * If a choicer has been played for this line or not
     */
    var choicerPlayed:Bool = false;
    
    /**
     * the settings used to customize this dialogue box
     */
    public var settings:CtDialogueBoxSettings;
    
    /**
     * you can set these settings globally, and they will be applied when not passing arguments into CtDialogueBox!!
     */
    public static var defaultSettings:CtDialogueBoxSettings = null;
    
    /**
     * is this dialogue box open now?
     */
    public var open:Bool = false;
    
    /**
     * the function that should happen when the dialogue is finished.
     */
    public var onComplete = new FlxTypedSignal<Void->Void>();
    
    /**
     * the function that should happen when you advance a dialogue line. this gives back the data for that line
     */
    public var onLineAdvance = new FlxTypedSignal<DialogueData->Void>();
    
    /**
     * this is the function that process events on each dialogue line!!
     */
    public var onEvent = new FlxTypedSignal<String->Void>();
    
    /**
     * this is the function that triggers when a choicer option is selected.
     */
    public var onChoicerSelected = new FlxTypedSignal<String->Void>();
    
    /**
     * The list of effectdatas
     */
    public static var effects:Array<EffectData> = [];
    
    /**
     * have the base text effects been added already?
     */
    public static var baseEffectsAdded:Bool = false;
    
    /**
     * The strings containing the typable texts and the real ones
     */
    var textEffectReplacements:Array<Array<String>> = [];
    
    var lastPositionModifier:FlxPoint;

    public var textReplacements:Array<Array<String>> = [];

    public static var initiated:Bool  = false;
    
    public static var registry:CtJsonRegistry;

    public function new(?settings:CtDialogueBoxSettings = null):Void{
        super();

        if(CtDialogueBox.initiated) init();

        initEffects();
        
        visible = false;

        if(defaultSettings != null && settings == null){
            settings = defaultSettings;    
        } else if(settings == null){
            settings = {};
        }
        
        this.settings = settings;
                
        dialogueBox = new FlxSprite();
        dialogueBox.antialiasing = settings.antialiasing;

        nameBox = new NameBox(settings, dialogueBox);
        
        dialoguePortrait = new DialoguePortrait(settings);
        if(!settings.portraitOnTopOfBox) add(dialoguePortrait);
        
        add(dialogueBox);
        add(nameBox);
        
        if(settings.portraitOnTopOfBox) add(dialoguePortrait);
                
        choicer = new Choicer(settings, dialogueBox);
        add(choicer);
        
        confirm = new ConfirmSprite(cast this);
        add(confirm);

        if(!preloadedFonts.get(settings.font + '_' + settings.fontSize)){
            if(settings.autoPreloadFont){
                preloadFont(settings.font, settings.fontSize);
            } else FlxG.log.warn('[CTDB] Your font and size combo (' + settings.font + '_' + settings.fontSize + ') isnt preloaded, which means your game may stutter while typing text. try using CtDialogueBox.preloadFont() or set autoPreloadFont to true while initializing your dialogue box.');  
        }
        
		textbox = new Textbox(0, 0, {
			color: settings.textColor ?? FlxColor.BLACK,
			font: settings.font,
            fontSize: settings.fontSize,
			textFieldWidth: settings.textFieldWidth == 0 ? dialogueBox.width : settings.textFieldWidth,
            numLines: settings.textRows
		}, settings);
        add(textbox);
        
        loadDialogueBoxGraphic();       
        
        antialiasing = settings.antialiasing;
    }
    
    override function update(elapsed:Float):Void{
        super.update(elapsed);
        
        if(busy) return;
        
        if(autoSkipping){
            if(textbox.status != WRITING){
                advanceLine(1);
            }
            return;
        }
        
        if((settings.pressedAcceptFunction() || settings.pressedSkipFunction()) && !choicer.playing){
            advanceLine(1);
        }

        confirm.updateSprite(textbox.status);
    }
    
    /**
     * call this to load the graphic for this dialogue box!! this is a function so that actors can have their own dialogue box images.
     * @param dialogueData the data for a dialogue line. can be null.
     * @param actorData the data for the current actor. can be null.
     */
    public function loadDialogueBoxGraphic(?dialogueData:DialogueData, ?actorData:ActorData):Void{
        lastCurDialogueBoxGraphicType = curDialogueBoxGraphicType;
        
        var useCustomBox:Bool = false;
        
        useCustomBox = (settings.boxImgPath != null || actorData != null && actorData.exists && actorData.customDialogueBoxImgPath != null);
        
        if(!useCustomBox){ //create a white box, since no image was provided
            curDialogueBoxGraphicType = Default;
            
            if(curDialogueBoxGraphicType == lastCurDialogueBoxGraphicType) {
                positionBox(actorData);      
                return;
            }
            
            dialogueBox.makeGraphic(300, 100, FlxColor.WHITE);
        } else { //load desired image
            var boxName:String = settings.boxImgPath;
            
            if(actorData != null && actorData.exists && actorData.customDialogueBoxImgPath != null){
                curDialogueBoxGraphicType = CustomActor;

                boxName = actorData.customDialogueBoxImgPath;               
            } else {
                curDialogueBoxGraphicType = Custom;

                boxName = settings.boxImgPath;
            }
                        
            var boxPath:String = (settings.dialogueImagePath + 'dialogueBox/' + boxName + '.png');
            
            if(curDialogueBoxGraphicType == lastCurDialogueBoxGraphicType && curDialogueBoxImgPath == boxPath) {
                positionBox(actorData);      
                return;
            }
            
            curDialogueBoxImgPath = boxPath;
            
            if(Assets.exists(boxPath)){
                dialogueBox.loadGraphic(boxPath);                
			}
			else
			{
                FlxG.log.warn('[CTDB] Can\'t find Dialogue Box Image: "$boxPath", loading default box.');
                dialogueBox.makeGraphic(300, 100, FlxColor.WHITE);
            }
        }
        
        positionBox(actorData);      
    }
    
    /**
     * call this to position the box and text properly
     */
    public function positionBox(?actorData:ActorData, ?modifier:FlxPoint):Void{
        if(modifier == null && lastPositionModifier != null){
            modifier = lastPositionModifier;
        } else if(modifier != null){
            lastPositionModifier = modifier;
        }

        if(modifier == null) dialogueBox.screenCenter(); else dialogueBox.setPosition(modifier.x, modifier.y);            
        if(actorData != null){
            dialogueBox.x += actorData.boxOffsetX;
            dialogueBox.y += actorData.boxOffsetY;    
        }

        if(settings.boxPosition != null){
            dialogueBox.setPosition(dialogueBox.x + settings.boxPosition.x, dialogueBox.y + settings.boxPosition.y);
        }  
        
        if(textbox != null){
            textbox.x = dialogueBox.x + settings.textOffset.x;
            textbox.y = dialogueBox.y + settings.textOffset.y;
            textbox.settings.textFieldWidth = (settings.textFieldWidth == 0 ? dialogueBox.width : settings.textFieldWidth) += (actorData == null ? 0 : actorData.widthOffset);
        }   
    }
    
    /**
     * call this to open the dialogue box and play its opening animation
     */
    public function openBox():Void{
        curLine = 0;
        curDialogueFile = 0;
        
        open = true;
        
        visible = true;
        
        busy = false;
        playDialogue();

        playUISound(settings.soundOpenPath);
    }
    
    /**
     * call this to close the dialogue box and play its closing animation
     */
    public function closeBox():Void{
        open = false;

        busy = true;    
        
        clearSounds();
        
        onComplete.dispatch();
        
        visible = false;

        playUISound(settings.soundClosePath);
    }
    
    /**
     * call this to start playing the dialogue
     */
    public function playDialogue():Void{
        if(dialogueFiles == null || dialogueFiles.length <= 0){
            FlxG.log.warn('[CTDB] There aren\'t any dialogue files loaded! Use loadDialogueFiles() first!');
            return;
        }
        
        advanceLine(0);
    }
    
    /**
     * call this to advance the dialogue box!!
     * @param amount the amount of lines to jump forward
     */
    public function advanceLine(amount:Int):Void{
        if(amount > 0 && textbox.status == WRITING){
            textbox.skipLine();
            return;
        }
        
        var currentLine = dialogueFiles[curDialogueFile].dialogueLines[curLine];
        
        if(amount > 0 && currentLine.choicerOptions.length > 0 && !choicerPlayed){ // do choicer!!
            openChoicer(currentLine.choicerOptions);
            choicerPlayed = true;
            return;
        }
                        
        curLine += amount;
        
        if(curLine >= dialogueFiles[curDialogueFile].dialogueLines.length){ //end of dialogue
            curDialogueFile ++;
            if(curDialogueFile >= dialogueFiles.length){ //end of files
                closeBox();
            } else {
                curLine = 0;
                advanceLine(0);
            }
            
            return;
        }        
        
        var dialogueData = dialogueFiles[curDialogueFile].dialogueLines[curLine];
        
        var actorData = CtDialogueBox.registry.get(ActorData, dialogueData.actor);
        
        //set continuing before anything else
        continuing = dialogueData.continueLine;
        
        //set the correct dialogue box
        loadDialogueBoxGraphic(dialogueData, actorData);
        
        //set the text
        if(continuing){
            lastText = currentText;
            currentText = lastText + dialogueData.dialogue;
            
            textbox.prepareString(replaceText(currentText));
        } else {
            lastText = currentText;
            currentText = dialogueData.dialogue;
            
            textbox.setText(replaceText(currentText));            
        }
        
        //set the proper text speed
        textbox.settings.charactersPerSecond = (1 / dialogueData.speed);
        
        //set the proper text color
        var theColor:FlxColor = (actorData.exists ? actorData.textColor : settings.textColor);
        textbox.settings.color = theColor;
        
        //set the current sound mode
        if(dialogueData.voiceLine != ''){
            currentSoundMode = VoiceLine;
        } else if(actorData.exists && actorData.textSound != ''){
            currentSoundMode = TextSound;
        } else {
            currentSoundMode = None;
        }
        
        //clear the sound from the previous lines, then set the new sounds
        clearSounds();
        setSounds(dialogueData, actorData);
        
        // play advance sound if applicable
        playUISound(settings.soundAdvancePath);

        //update the dialogue portrait
        dialoguePortrait.updatePortrait(dialogueData, actorData);
        
        //update the textbox position to account for portraits
        if(dialoguePortrait.onScreen){
            if(dialoguePortrait.curRight){
                textbox.x += settings.portraitBoxOffsetRight;
            } else {
                textbox.x += settings.portraitBoxOffsetLeft;
            }
        }
        
        //update the field width to account for portraits
        if(dialoguePortrait.onScreen){
            if(dialoguePortrait.curRight && settings.portraitFieldWidthRight != 0){
                textbox.settings.textFieldWidth = settings.portraitFieldWidthRight;
            } else if(settings.portraitFieldWidthLeft != 0){
                textbox.settings.textFieldWidth = settings.portraitFieldWidthLeft;
            }
        }
        
        //update the name box
        nameBox.updateName(actorData);

        // auto skip ?  ok
        autoSkipping = dialogueData.autoSkip;
        
        // reset the choicer
        choicerPlayed = false;

        // set choicer color 
        var selectedColor:FlxColor = (actorData.exists ? actorData.choicerSelectedTextColor : settings.choicerSelectedColor);
        var unselectedColor:FlxColor = (actorData.exists ? actorData.choicerUnselectedTextColor : settings.choicerNonSelectedColor);
        choicer.changeColors(selectedColor, unselectedColor);

        //start typing!!
        if(continuing){
            var previousLine:Int = textbox.currentLineIndex;
            var previousCharacter:Int = textbox.currentCharacterIndex;
            
            textbox.bring();            

            textbox.currentLineIndex = previousLine;
            textbox.currentCharacterIndex = previousCharacter;
        } else {
            textbox.lastWord = 'THISISNTAREALWORD';
            textbox.bring();            
        }
        
        confirm.updateSprite(WRITING);
        
        // call advance function!!
        onLineAdvance.dispatch(dialogueData);
        
        //call events!!
        for(event in dialogueData.events){
            onEvent.dispatch(event);
        }   
    }
    
    /**
     * call this to clear the sounds used previously
     */
    function clearSounds():Void{
        if(voiceLineSound != null){
            voiceLineSound.stop();
            voiceLineSound.destroy();
            voiceLineSound = null;
        }
        for(i in textSounds){
            if(i != null){
                i.stop();
                i.destroy();
            }
        }
        textSounds = [];
    }
    
    /**
     * call this to set the sounds for this line!!
     */
    function setSounds(dialogueData:DialogueData, actorData:ActorData):Void{
        var sndExtension:String = #if desktop '.ogg'; #end #if html5 '.mp3'; #end
        
        switch(currentSoundMode){
            case VoiceLine:
                var sndPath:String = settings.dialogueSoundPath + 'voiceLines/' + dialogueData.voiceLine + sndExtension;
                
                if(Assets.exists(sndPath)){
                    voiceLineSound = CtSound.load(sndPath, 1, false);
                    FlxG.sound.list.add(voiceLineSound);
                    voiceLineSound.play();
                    
                    voiceLineSound.pitch = dialogueData.diaPitch;
                } else {
                    FlxG.log.warn('[CTDB] Can\'t find Voice Line: "$sndPath".');
                    currentSoundMode = None;
                }
            case TextSound:                                
                var sndPath:String = settings.dialogueSoundPath + 'textSounds/' + actorData.textSound;

                if (Assets.exists(sndPath + '1' + sndExtension)){ //multiple sounds
                    var counter:Int = 1;
                    
                    while(Assets.exists(sndPath + Std.string(counter) + sndExtension)){
                        textSounds.push(CtSound.load(sndPath + Std.string(counter) + sndExtension, actorData.textSoundVolume));
                        counter++;
                    }			
                } else if (Assets.exists(sndPath + sndExtension)){
                    textSounds.push(CtSound.load(sndPath + sndExtension, actorData.textSoundVolume));
                }
                
                if(textSounds.length < 1){
                    FlxG.log.warn('[CTDB] Can\'t find Text Sounds: "' + (sndPath + sndExtension) + '".');
                    currentSoundMode = None;
                } else {                    
                    for(textSnd in textSounds){
                        textSnd.pitch = dialogueData.diaPitch;  
                    }
                }
                
                textbox.characterDisplayCallbacks = [];
                
                textbox.characterDisplayCallbacks.push(function(character:Text)
                {
                    if(currentSoundMode == TextSound && !settings.excludedTextSoundCharacters.contains(character.text)){
                        for(i in textSounds){
                            if(i.playing) i.stop();
                        }
                        FlxG.random.getObject(textSounds).play(true);                        
                    }
                });
            case None:
                // do nothing
        }
    }

    function playUISound(path:String):Void{
        if(path == "") return;

        var sndExtension:String = #if desktop '.ogg'; #end #if html5 '.mp3'; #end

        var realPath = settings.dialogueSoundPath + "ui/" + path + sndExtension;

        if(Assets.exists(realPath)){
            CtSound.play(realPath);
        } else {
            FlxG.log.warn('[CTDB] Can\'t find UI sound: "' + (realPath) + '".');
        }
    }
    
    /**
     * Call this to open the choicer box and hide the text options
     * @param choicerOptions the list of options to display
     */
    function openChoicer(choicerOptions:Array<ChoicerOptionData>):Void{
        textbox.visible = false;
        nameBox.visible = false;
        dialoguePortrait.visible = false;
        
        choicer.openChoicer(choicerOptions, function(choicerOption:ChoicerOptionData):Void{
            if(!choicerOption.continueDialogue){
                dialogueFiles[curDialogueFile].dialogueLines.resize(curLine + 1);    
            }
            
            for(dialogueFile in choicerOption.dialogue){
                addDialogueFile(dialogueFile);
            }
            
            onChoicerSelected.dispatch(choicerOption.tag);
            
            textbox.visible = true;
            nameBox.visible = true;
            dialoguePortrait.visible = true;
        
            advanceLine(1); 
        });
    }
    
    public function setTextReplacements(replace:Array<Array<String>>){
        if(replace == null){
            this.textReplacements = [];
        } else {
            this.textReplacements = replace;
        } 
    }

    /**
     * call this to load which json files to play on this dialogue box.
     * @param dialogueNames the names of the json files to play. eg: ['dia_one', 'subfolder/dia_two']
     */
    public function loadDialogueFiles(dialogueNames:Array<String>):Void{
        dialogueFiles = [];
        
        for(i in dialogueNames){
            addDialogueFile(i);
        }
    }
    
    public function addDialogueFile(dialogueName:String):Void{
        var jsonPath:String = (settings.dialogueDataPath + 'content/' + dialogueName + '.json');
            
        var data:DialogueFile = null;

        if(registry.getRegistry(DialogueFile).exists(jsonPath)){
            data = registry.get(DialogueFile, jsonPath);
        } else {
            data = new DialogueFile(jsonPath);
        }

        if(data.dialogueLines == null) return;
        dialogueFiles.push(data);
    }

    public function addDialogueFileDirectly(data:DialogueFile):Void{            
        if(data.dialogueLines == null) return;
        dialogueFiles.push(data);
    }

    /**
     * the list of fonts that have been preloaded
     */
    public static var preloadedFonts:Map<String, Bool> = [];
    
    /**
     * call this to preload the letters of a font. if you dont, your program might stutter when loading long dialogues. sorry this system is really jank D:
     * this is recommended to be called at the start of your program
     * @param font the path to your font
     * @param size the size of your font 
     */
    public static function preloadFont(font:String = null, size:Int = 15):Void{
        if(font == null) font = FlxAssets.FONT_DEFAULT; else {
           if(!Assets.exists(font) && font != FlxAssets.FONT_DEFAULT && font != FlxAssets.FONT_DEBUGGER){
                FlxG.log.warn('[CTDB] Can\'t find Font file: "$font".');
                return;
            }    
        }
        
        if(preloadedFonts.get(font + '_' + size)){
            FlxG.log.warn('[CTDB] Already preloaded font: "' + font + '_' + size + '".');
            return;
        }
        
        for (i in [
			" ", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "a", "b",
			"c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "!", "@", "#", "$", "%",
			"^", "&", "*", "(", ")", "-", "_", "=", "+", "[", "]", "{", "}", ";", ":", "'", "\"", ",", ".", "<", ">", "/", "?", "`", "~", "0", "1", "2",
			"3", "4", "5", "6", "7", "8", "9"
		])
		{
			var testBitmapText = new FlxText();
			testBitmapText.fieldWidth = 0;
			testBitmapText.text = i;
			testBitmapText.setFormat(font, size, FlxColor.WHITE, LEFT);
			testBitmapText.draw(); // regenerate its graphic

			var graphic:FlxGraphic = FlxGraphic.fromBitmapData(testBitmapText.pixels, true, font + '_' + size + '_' + i, true);
			graphic.persist = true;
		}
        
        preloadedFonts.set(font + '_' + size, true);
    }
    
    /**
     * Call this to initialize all of the effects and stuff
     */
    function initEffects():Void{
        if(!baseEffectsAdded){
            addBaseEffects();    
        }
        
        TextEffectArray.effectClasses = [];
        
        for(textEffect in effects){
            if(!TextEffectArray.effectClasses.contains(textEffect.effectClass)){
                TextEffectArray.effectClasses.push(textEffect.effectClass);
            }
        }
        
        for(i in 0...effects.length){
            var effect = effects[i];
            
            var input1:String = effect.typableStartText;
            var input2:String = effect.startText;
            
            var input3:String = effect.typableEndText;
            var input4:String = effect.endText;
            
            var trueNum:Int = 0;
            
            for(trueNumGet in 0...TextEffectArray.effectClasses.length){
                if(TextEffectArray.effectClasses[trueNumGet] == effect.effectClass){
                    trueNum = trueNumGet;
                    break;
                }
            }
            
            input2 = input2.replace("[NUM]", (trueNum < 10 ? "0" + Std.string(trueNum) : Std.string(trueNum)));
            input4 = input4.replace("[NUM]", (trueNum < 10 ? "0" + Std.string(trueNum) : Std.string(trueNum)));

            textEffectReplacements.push([input1, input2]);
            textEffectReplacements.push([input3, input4]);
        }
    }
    
    /**
     * Call this to add the text effects included in the orignal textbox
     */
    function addBaseEffects():Void{
        baseEffectsAdded = true;
        
        addTextEffect({typableStartText: "[[RAINBOW]]", typableEndText: "[[ENDRAINBOW]]", startText: "@[NUM]331640A", endText: "@[NUM]0", effectClass: RainbowEffect});
        addTextEffect({typableStartText: "[[WAVE]]", typableEndText: "[[ENDWAVE]]", startText: "@[NUM]331640A", endText: "@[NUM]0", effectClass: WaveEffect});
        addTextEffect({typableStartText: "[[SHAKE]]", typableEndText: "[[ENDSHAKE]]", startText: "@[NUM]331640A", endText: "@[NUM]0", effectClass: ShakeEffect});
    }
    
    /**
     * Call this to add a new text effect!!!!
     * @param effect the effect to add
     */
    public static function addTextEffect(effect:EffectData):Void{
        effects.push(effect);
    }
    
    /**
     * call this to replace the text effect text with the ones that will actually do something
     * @param input the dialogue text
     * @return text with proper effects
     */
    function replaceTextEffects(input:String):String
    {
        for(i in textEffectReplacements){
            input = input.replace(i[0], i[1]);    
        }
        
        return input;
    }

    function replaceText(input:String):String
    {
        for(i in textReplacements){
            input = input.replace(i[0], i[1]);    
        }

        input = replaceTextEffects(input);

        return input;
    }

    public static function init(?settings:CtDialogueBoxSettings):Void{
        if(initiated) return;

        initiated = true;

        if(settings == null) settings = new CtDialogueBoxSettings();

        CtDialogueBox.defaultSettings = settings;

        registry = new CtJsonRegistry();
        registry.addRegistry(ActorData, ActorData.getListOfActors());
        registry.addRegistry(DialogueFile, DialogueFile.getListOfDialogue());
        registry.addRegistry(FaceOffsetData, FaceOffsetData.getAllFaceOffsets());
    }
}