package io.github.kisara115522.diverelay;

import android.content.Context;
import org.json.JSONObject;
import java.util.Scanner;

/** One local preference and the shared English display catalog. */
final class Language {
    private static volatile JSONObject catalog;
    private static volatile boolean english;

    static void initialize(Context app) {
        if(catalog==null){
            try(Scanner input=new Scanner(app.getAssets().open("guide/English.json"),"UTF-8")){
                catalog=new JSONObject(input.useDelimiter("\\A").next());
            }catch(Exception e){
                android.util.Log.e("SkydiveMobile","Localization catalog unavailable");
            }
        }
        String preference=selection(app);
        english="en".equals(preference) || ("system".equals(preference) &&
            !"zh".equals(app.getResources().getConfiguration().getLocales().get(0).getLanguage()));
    }

    static String selection(Context app) {
        return app.getSharedPreferences("display",Context.MODE_PRIVATE).getString("language","system");
    }

    static void select(Context app,String value) {
        if(!"zh".equals(value) && !"en".equals(value) && !"system".equals(value))return;
        app.getSharedPreferences("display",Context.MODE_PRIVATE).edit().putString("language",value).apply();
        initialize(app);
    }

    static boolean english(){return english;}
    static String tr(String source){
        JSONObject current=catalog;
        return english && current!=null ? current.optString(source,source) : source;
    }
}
