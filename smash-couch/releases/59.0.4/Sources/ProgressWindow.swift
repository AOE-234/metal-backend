import AppKit
import SwiftUI

@MainActor struct ProgressWindow: View {
    let library: ProgressLibrary
    let active: URL?
    let warning: Bool
    let begin: (URL,Bool) -> Void
    let importing: (Bool) -> Void
    @State private var choices:[SavedGame]=[]
    @State private var chosen:SavedGame?
    @State private var message=""
    @State private var waiting=true
    @State private var busy=false
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack(spacing:10){
                Image(systemName:"gamecontroller.fill").font(.system(size:26)).foregroundStyle(.mint)
                Text("SMASH COUCH").font(.system(size:14,weight:.bold,design:.rounded)).tracking(2)
                Spacer()
                Text("Saved games").font(.callout).foregroundStyle(.secondary)
            }
            Text(warning ? "Your last save needs a check" : active == nil ? "Pick a save to continue" : "Your saved games")
                .font(.system(size:33,weight:.bold,design:.rounded))
            Text(explanation).font(.title3).foregroundStyle(.primary.opacity(0.82))
                .fixedSize(horizontal:false,vertical:true)
            HStack(spacing:16) {
                if waiting || busy {
                    ProgressView().controlSize(.regular)
                } else {
                    Image(systemName:chosen == nil ? "questionmark.circle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(.mint).font(.system(size:28)).frame(width:32)
                }
                VStack(alignment:.leading,spacing:5) {
                    Text(busy ? "Preparing your saved game…" : waiting ? "Looking for your saves…" :
                        chosen.map { "Saved " + $0.dateText } ?? "No save picked yet")
                        .font(.system(size:18,weight:.semibold,design:.rounded))
                    Text(busy ? "Please leave this window open." : waiting ? "Nothing will change until you choose." : chosen?.label ?? "Choose a backup folder that includes your player account.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !waiting && !busy && (choices.count > 1 || (!choices.isEmpty && !choices.contains(where: { $0 == chosen }))) {
                    Menu("Other saves") {
                        ForEach(choices.indices,id:\.self) { n in
                            let item=choices[n]
                            Button(item.dateText+" · "+item.label) {chosen=item; message=""}
                        }
                    }.fixedSize()
                }
            }.frame(minHeight:54).padding(18)
                .background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:15))
            if !message.isEmpty {
                Text(message).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true)
            }
            HStack(spacing:10) {
                Button(chosen == nil ? "Choose a backup…" : "Choose another backup…",action:pick)
                if active != nil {
                    Button("Check game files…"){if let active {begin(active,true)}}
                }
                Spacer()
            }
            Text(active == nil ? "Your original save stays untouched. Next time, Smash Couch will remember where you left off. Hold Option while opening the app to switch saves." : "Your current game stays separate. You can switch back later by holding Option while opening Smash Couch.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            HStack(spacing:12) {
                Button("Cancel"){ NSApp.terminate(nil) }.keyboardShortcut(.cancelAction)
                Spacer()
                if let active {Button("Keep current save"){ begin(active,false) }}
                Button(active == nil ? "Continue from this date" : "Start from this date",action:copy)
                    .buttonStyle(.borderedProminent).controlSize(.large).disabled(chosen==nil || waiting)
            }
        }
        .frame(width:540,alignment:.leading).padding(32).disabled(busy).tint(.mint)
        .task {
            let store=library
            let all=await Task.detached(priority:.utility){store.options()}.value
            choices = all.filter { $0.data.path != active?.appendingPathComponent("Data").path }
            if chosen == nil { chosen = choices.first }
            waiting=false
        }
    }

    private var explanation:String {
        if warning {return "We couldn’t check your last save, so we kept the game closed. Choose a backup to continue."}
        if active != nil {return "Keep playing your current save or choose another date. The game waits for you to press Start."}
        if !waiting && chosen == nil {return "We couldn’t find a complete save. If you have a backup, choose the whole folder. You can also cancel and come back later."}
        return "Check the date below. If you played after that, look for a newer backup. The game waits for you to press Start."
    }
    private func pick(){
        let panel=NSOpenPanel()
        panel.title="Choose a saved game"
        panel.prompt="Check save"
        panel.message="Pick the whole backup folder or the Data folder inside it. Nothing will be moved."
        panel.canChooseDirectories=true
        panel.canChooseFiles=false
        panel.allowsMultipleSelection=false
        panel.resolvesAliases=false
        guard panel.runModal() == .OK, let picked=panel.url else {return}
        do {
            chosen=try ProgressFiles.resolve(picked,label:"Folder you picked")
            message=""
        } catch {
            chosen=nil
            message="That folder is missing part of the saved game or its player account. Please pick the whole backup folder."
        }
    }
    private func copy(){
        guard let save=chosen,!busy,!waiting else {return}
        guard let lock=try? library.acquire() else {
            message="Another Smash Couch window is already open. Close it, then try again."
            return
        }
        busy=true
        importing(true)
        message=""
        let store=library
        let bundle=LobbyGate.resources
        let expected=active
        Task {
            do {
                let profile=try await Task.detached(priority:.utility){
                    if let current=try? store.active(), current.path != expected?.path {throw ProgressFiles.changed}
                    return try store.create(from:save,resources:bundle,running:NativeSessionRecovery.emulatorRunning)
                }.value
                close(lock)
                importing(false)
                busy=false
                begin(profile,false)
            }catch{
                close(lock)
                importing(false)
                busy=false
                message=(error as? LobbyError)?.reason ?? "Smash Couch couldn’t prepare those files safely. Your original save is still untouched. Check your Mac’s free space or pick another folder."
            }
        }
    }
}

