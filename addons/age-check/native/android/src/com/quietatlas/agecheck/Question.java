package com.quietatlas.agecheck;

import android.app.Activity;
import com.google.android.gms.tasks.Task;
import com.google.android.play.agesignals.AgeSignalsAccessRequest;
import com.google.android.play.agesignals.AgeSignalsException;
import com.google.android.play.agesignals.AgeSignalsManager;
import com.google.android.play.agesignals.AgeSignalsRequest;
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest;
import com.google.android.play.agesignals.model.AgeSignalsErrorCode;
import com.google.android.play.agesignals.model.AgeSignalsStatus;
import com.google.android.play.agesignals.model.ApplicableAgeFeature;
import java.util.function.Consumer;

/** Asks for an age only where Google Play says a law makes sharing it mandatory. */
final class Question {
    private Question() {}

    static void ask(AgeSignalsManager play, Activity activity, Consumer<String> answer) {
        then(() -> play.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build()), false, answer, applicable -> {
            if (!applicable.features().contains(ApplicableAgeFeature.MANDATORY_SHARING)) {
                answer.accept("free");
                return;
            }
            then(() -> play.requestAgeSignalsAccess(AgeSignalsAccessRequest.builder().setActivity(activity).build()), true, answer, access -> {
                Integer status = access.ageSignalsStatus();
                if (status == null || status != AgeSignalsStatus.SHARED) {
                    answer.accept("unknown");
                    return;
                }
                then(() -> play.checkAgeSignals(AgeSignalsRequest.builder().build()), true, answer, signals ->
                    answer.accept(signals.ageLower() == null ? "unknown" : "from:" + signals.ageLower()));
            });
        });
    }

    private interface Call<T> {
        Task<T> start();
    }

    private static <T> void then(Call<T> call, boolean lawApplies, Consumer<String> answer, Consumer<T> next) {
        try {
            call.start().addOnCompleteListener(Runnable::run, task -> {
                if (task.isSuccessful()) {
                    next.accept(task.getResult());
                } else {
                    answer.accept(problem(task.getException(), lawApplies));
                }
            });
        } catch (RuntimeException e) {
            answer.accept("later");
        }
    }

    /** Only these mean the question can never be answered here. An outdated Play Store updates itself. */
    private static String problem(Exception e, boolean lawApplies) {
        int code = e instanceof AgeSignalsException ? ((AgeSignalsException) e).getErrorCode() : 0;
        switch (code) {
            case AgeSignalsErrorCode.PLAY_STORE_NOT_FOUND:
            case AgeSignalsErrorCode.PLAY_SERVICES_NOT_FOUND:
            case AgeSignalsErrorCode.APP_NOT_OWNED:
            case AgeSignalsErrorCode.DEVICE_NOT_SUPPORTED:
                return lawApplies ? "unknown" : "unable";
            default:
                return "later";
        }
    }
}
