package com.quietatlas.agecheck;

import android.app.Activity;
import com.google.android.play.agesignals.AgeSignalsManagerFactory;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Lets the game ask Google Play for the player's age range. The answers are explained in src/core/ages.gd. */
public final class AgeCheck extends GodotPlugin {
    private String answer = "";

    public AgeCheck(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "AgeCheck";
    }

    @UsedByGodot
    public void ask() {
        Activity activity = getActivity();
        if (activity == null) {
            set("later");
            return;
        }
        activity.runOnUiThread(() -> {
            try {
                Question.ask(AgeSignalsManagerFactory.create(activity.getApplicationContext()), activity, this::set);
            } catch (RuntimeException e) {
                set("later");       // a broken store must not close the game
            }
        });
    }

    /** Returns nothing while the answer is on its way. */
    @UsedByGodot
    public synchronized String take() {
        String result = answer;
        answer = "";
        return result;
    }

    private synchronized void set(String value) {
        answer = value;
    }
}
