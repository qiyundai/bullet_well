package com.quietatlas.agecheck;

import android.app.Activity;
import com.google.android.play.agesignals.AgeSignalsAccessResult;
import com.google.android.play.agesignals.AgeSignalsException;
import com.google.android.play.agesignals.AgeSignalsResult;
import com.google.android.play.agesignals.ApplicableAgeFeaturesResult;
import com.google.android.play.agesignals.model.AgeRangeSource;
import com.google.android.play.agesignals.model.AgeSignalsErrorCode;
import com.google.android.play.agesignals.model.AgeSignalsStatus;
import com.google.android.play.agesignals.model.ApplicableAgeFeature;
import com.google.android.play.agesignals.testing.FakeAgeSignalsManager;
import java.util.Collections;
import java.util.ArrayList;
import java.util.List;
import java.util.function.Consumer;

public final class QuestionTest {
    private static int fails = 0;

    private static void expect(String wanted, String what, Consumer<FakeAgeSignalsManager> setUp) {
        FakeAgeSignalsManager play = new FakeAgeSignalsManager();
        setUp.accept(play);
        List<String> answers = new ArrayList<>();
        Question.ask(play, new Activity(), answers::add);
        boolean ok = answers.equals(List.of(wanted));
        fails += ok ? 0 : 1;
        System.out.println((ok ? "  ok   " : "  FAIL ") + what + ": " + answers);
    }

    private static void law(FakeAgeSignalsManager play) {
        play.setNextApplicableAgeFeaturesResult(ApplicableAgeFeaturesResult.builder().setFeatures(Collections.singleton(ApplicableAgeFeature.MANDATORY_SHARING)).build());
    }

    private static void access(FakeAgeSignalsManager play, int status) {
        law(play);
        play.setNextAgeSignalsAccessResult(AgeSignalsAccessResult.builder().setAgeSignalsStatus(status).build());
    }

    private static void age(FakeAgeSignalsManager play, Integer lower, Integer upper) {
        access(play, AgeSignalsStatus.SHARED);
        play.setNextAgeSignalsResult(AgeSignalsResult.builder().setAgeRangeSource(AgeRangeSource.TIER_B).setAgeLower(lower).setAgeUpper(upper).build());
    }

    public static void main(String[] args) {
        expect("free", "no law", play -> play.setNextApplicableAgeFeaturesResult(ApplicableAgeFeaturesResult.builder().setFeatures(Collections.emptySet()).build()));
        expect("from:0", "under 13", play -> age(play, 0, 12));
        expect("from:13", "13 to 15", play -> age(play, 13, 15));
        expect("from:18", "adult", play -> age(play, 18, null));
        expect("unknown", "shared without an age", play -> age(play, null, null));
        expect("unknown", "refused", play -> access(play, AgeSignalsStatus.NOT_SHARED));
        expect("unknown", "not verified yet", play -> access(play, AgeSignalsStatus.VERIFICATION_REQUIRED));
        for (int code : new int[] {AgeSignalsErrorCode.PLAY_STORE_NOT_FOUND, AgeSignalsErrorCode.PLAY_SERVICES_NOT_FOUND, AgeSignalsErrorCode.APP_NOT_OWNED, AgeSignalsErrorCode.DEVICE_NOT_SUPPORTED}) {
            expect("unable", "can't check, error " + code, play -> play.setNextApplicableAgeFeaturesException(new AgeSignalsException(code)));
            expect("unknown", "can't check where a law applies, error " + code, play -> {
                law(play);
                play.setNextRequestAgeSignalsAccessException(new AgeSignalsException(code));
            });
        }
        for (int code : new int[] {AgeSignalsErrorCode.API_NOT_AVAILABLE, AgeSignalsErrorCode.NETWORK_ERROR, AgeSignalsErrorCode.CANNOT_BIND_TO_SERVICE, AgeSignalsErrorCode.PLAY_STORE_VERSION_OUTDATED,
                AgeSignalsErrorCode.PLAY_SERVICES_VERSION_OUTDATED, AgeSignalsErrorCode.CLIENT_TRANSIENT_ERROR, AgeSignalsErrorCode.SDK_VERSION_OUTDATED, AgeSignalsErrorCode.INTERNAL_ERROR}) {
            expect("later", "failed for now, error " + code, play -> play.setNextApplicableAgeFeaturesException(new AgeSignalsException(code)));
        }
        expect("later", "connection lost at the last step", play -> {
            access(play, AgeSignalsStatus.SHARED);
            play.setNextAgeSignalsException(new AgeSignalsException(AgeSignalsErrorCode.NETWORK_ERROR));
        });
        System.out.println("age question done, fails=" + fails);
        System.exit(fails);
    }
}
