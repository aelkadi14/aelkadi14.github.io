
library(ggplot2)
library(dplyr)
library(tidyr)
library(stringr)
library(lubridate)
library(caret)
library(xgboost)
library(caTools)
library(fastDummies)
   

#data <- read.csv("C:/Users/abrady4/Documents/final_project_df2.csv")     
data <- read.csv('Users/alainabrady/Desktop/Human Performance/final_project_df.csv')

data <- na.omit(data)

set.seed(123)  # Ensures reproducibility
sampled_df <- sample_n(data, 30000)



sampled_df <- sampled_df %>%
  mutate(
    company_name = as.factor(company_name),
    industry_description = as.factor(industry_description)
  )

sampled_df <- sampled_df %>%
  filter(dafw_num_away > 0)

   
#fix the date time issues
sampled_df$date_of_incident <- mdy(sampled_df$date_of_incident)  

sampled_df <- sampled_df %>%
  mutate(
    time_started_work = sub("\\.000$", "", time_started_work),
    time_of_incident = sub("\\.000$", "", time_of_incident))

sampled_df <- sampled_df %>%
  mutate(
    time_started_work_numeric = as.numeric(format(strptime(time_started_work, format = "%H:%M:%S"), "%H")) + 
                                as.numeric(format(strptime(time_started_work, format = "%H:%M:%S"), "%M")) / 60 + 
                                as.numeric(format(strptime(time_started_work, format = "%H:%M:%S"), "%S")) / 3600
  )

sampled_df <- sampled_df %>%
  mutate(
    time_incident_work_numeric = as.numeric(format(strptime(time_of_incident, format = "%H:%M:%S"), "%H")) + 
                                as.numeric(format(strptime(time_of_incident, format = "%H:%M:%S"), "%M")) / 60 + 
                                as.numeric(format(strptime(time_of_incident, format = "%H:%M:%S"), "%S")) / 3600
  )

# Define the day_calc function
day_calc <- function(dates) {
  x <- as.POSIXct(dates)
  return(floor(unclass(x) / 86400))  # Convert to days
}

# Apply the function to a 'Date' column (e.g., date_of_incident)
sampled_df <- sampled_df %>%
  mutate(days = day_calc(date_of_incident))
   

     
sampled_df <- sampled_df %>%
  mutate(
    death_indicator = ifelse(date_of_death != "", 1, 0)
  )
   

     
temp <- dummy_cols(
  sampled_df,
  select_columns = c("industry_description", "establishment_type", "incident_outcome", "type_of_incident", "injured_body_part_1", "injured_body_part_2", "injury_1", "injury_2", "injury_3", "state"),

  remove_selected_columns = TRUE

  )
   

     
t1 <- colSums(temp[,29:ncol(temp)], na.rm = TRUE)
   

     
drop_cols <- which(t1 < 10) + 28
   

     
sampled_df <- temp[,-drop_cols]
   


     
sampled_df <- sampled_df %>%
  mutate(
    size = as.numeric(size),  
    dafw_num_away = as.numeric(dafw_num_away),  
    djtr_num_tr = as.numeric(djtr_num_tr),
    time_started_work_numeric = as.numeric(time_started_work_numeric),
    time_incident_work_numeric = as.numeric(time_incident_work_numeric),
    days = as.numeric(days)
  )

library(lubridate)


month_only <- month(sampled_df$date_of_incident)
sampled_df$incident_month <- month_only
   
     
sampled_df <- sampled_df %>%
  select(-c(3, 5, 8:24))


     
hist(sampled_df$dafw_num_away, breaks = 30, main = "Distribution of dafw_num_away", col = "lightblue")
   

set.seed(12345)
split <- sample.split(sampled_df$dafw_num_away, SplitRatio = 0.7)

train_data <- subset(sampled_df[, c(1:ncol(sampled_df))], split == TRUE)
test_data <- subset(sampled_df[, c(1:ncol(sampled_df))], split == FALSE)

# Create training matrix
dtrain <- xgb.DMatrix(data = as.matrix(train_data[, c(1, 3, 6:9, 12:ncol(train_data))]), label = as.numeric(train_data$dafw_num_away))
#Create test matrix
dtest <- xgb.DMatrix(data = as.matrix(test_data[, c(1, 3, 6:9, 12:ncol(train_data))]), label = as.numeric(test_data$dafw_num_away))
   


     
set.seed(12345)
bst_1 <- xgboost(data = dtrain, 
               nrounds = 100, 
               verbose = 1,
               print_every_n = 20, 
               objective = "reg:squarederror", 
               eval_metric = c("rmse"),
               eval_metric = c("mae"))
   

     
# Extract importance
imp_mat <- xgb.importance(model = bst_1)
# Plot importance (top 10 variables)
xgb.plot.importance(imp_mat, top_n = 10)
   

     

predictions <- predict(bst_1, dtest)

rmse <- sqrt(mean((predictions - test_data$dafw_num_away)^2))
print(paste("RMSE:", rmse))

mae <- mean(abs(predictions - test_data$dafw_num_away))
print(paste("MAE:", mae))

rsq <- 1 - sum((predictions - test_data$dafw_num_away)^2) / sum((test_data$dafw_num_away - mean(test_data$dafw_num_away))^2)
print(paste("R-squared:", rsq))
   

     
set.seed(111111)
bst <- xgb.cv(data = dtrain, 
               nfold = 5, 
               eta = 0.01, 
               nrounds = 1000, 
               early_stopping_rounds = 20,
               verbose = 1, 
               nthread = 1, 
               print_every_n = 20, 
               objective = "reg:squarederror", 
               eval_metric = c("rmse", "mae"))
   

 # 328 iteration set to 600    
max_depth_vals = c(3, 5, 7, 10, 15)
min_child_weight  = c(1, 3, 5, 7, 10, 15)

cv_params <- expand.grid(max_depth_vals, min_child_weight)

names(cv_params) <- c("max_depth", "min_child_weight")


rmse_vec <- mae_vec <- rep(NA, nrow(cv_params))


for(i in 1:nrow(cv_params)){
  set.seed(111111)
  

  bst_tune <- xgb.cv(data = dtrain,   
                     nfold = 5,     
                     eta = 0.01,     
                     max_depth = cv_params$max_depth[i],  
                     min_child_weight = cv_params$min_child_weight[i],  
                     nrounds = 600, 
                     early_stopping_rounds = 20, 
                     verbose = 1,   
                     nthread = 1,   
                     print_every_n = 20,  
                     objective = "reg:squarederror", 
                     eval_metric = c("rmse"),
                     eval_metric = c("mae"))


  rmse_vec[i] <- bst_tune$evaluation_log$test_rmse_mean[bst_tune$best_ntreelimit]
   mae_vec[i] <- bst_tune$evaluation_log$test_mae_mean[bst_tune$best_ntreelimit]
  
}
   

     
res_db <- cbind.data.frame(cv_params, rmse_vec, mae_vec)
names(res_db)[3:4] <- c("rmse", "mae") 
res_db$max_depth <- as.factor(res_db$max_depth) 
res_db$min_child_weight <- as.factor(res_db$min_child_weight) 
ggplot(res_db, aes(y = max_depth, x = min_child_weight, fill = rmse)) +
  geom_tile() +
  theme_bw() +
  scale_fill_gradient2(low = "blue", 
    mid = "white",
    high = "red", 
    midpoint =mean(res_db$rmse), 
    space = "Lab", 
    na.value ="grey", 
    guide = "colourbar", 
    aesthetics = "fill") + 
  labs(x = "Minimum Child Weight", y = "Max Depth", fill = "RMSE") 
   

     
ggplot(res_db, aes(y = max_depth, x = min_child_weight, fill = mae)) +
  geom_tile() +
  theme_bw() +
  scale_fill_gradient2(low = "blue", 
    mid = "white",
    high = "red", 
    midpoint =mean(res_db$mae), 
    space = "Lab", 
    na.value ="grey", 
    guide = "colourbar", 
    aesthetics = "fill") + 
  labs(x = "Minimum Child Weight", y = "Max Depth", fill = "MAE") 
   


     
res_db

 #max depth 5 min child 1 

gamma_vals <- c(0, 0.05, 0.1, 0.15, 0.2) 


set.seed(111111)

rmse_vec <- mae_vec <- rep(NA, length(gamma_vals))

for(i in 1:length(gamma_vals)){
  bst_tune <- xgb.cv(data = dtrain, 
              nfold = 5, 
              eta = 0.05,
              max.depth = 5, 
              min_child_weight = 1, 
              gamma = gamma_vals[i], 
              nrounds = 150, 
              early_stopping_rounds = 50,
              verbose = 1, 
              nthread = 1,
              print_every_n = 20,
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))


  rmse_vec[i] <- bst_tune$evaluation_log$test_rmse_mean[bst_tune$best_ntreelimit]
   mae_vec[i] <- bst_tune$evaluation_log$test_mae_mean[bst_tune$best_ntreelimit]
}
   

     
cbind.data.frame(gamma_vals, rmse_vec, mae_vec)
   

     
# gamma of 0.1 

set.seed(111111)
bst <- xgb.cv(data = dtrain, 
              
              nfold = 5, 
               
              eta = 0.05,
              max.depth = 5, 
              min_child_weight = 1, 
              gamma = 0.1,

              nrounds = 150, 
              early_stopping_rounds = 50, 
               
              verbose = 1, 
              nthread = 1, 
              print_every_n = 20, 
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
             
   

# 100 rounds     

subsample <- c(0.6, 0.7, 0.8, 0.9, 1) 
colsample_by_tree <- c(0.6, 0.7, 0.8, 0.9, 1)


cv_params <- expand.grid(subsample, colsample_by_tree)
names(cv_params) <- c("subsample", "colsample_by_tree")


rmse_vec <- mae_vec <- rep(NA, nrow(cv_params)) 


for(i in 1:nrow(cv_params)){
  set.seed(111111)
  bst_tune <- xgb.cv(data = dtrain, 
              nfold = 5, 
              eta = 0.05,
              max.depth = 5, 
              min_child_weight = 1, 
              gamma = 0.1,

              subsample = cv_params$subsample[i], 
              colsample_bytree = cv_params$colsample_by_tree[i], 
              
              nrounds = 100, 
              early_stopping_rounds = 50, 
               
              verbose = 1,
              nthread = 1,
              print_every_n = 20,
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
  

  rmse_vec[i] <- bst_tune$evaluation_log$test_rmse_mean[bst_tune$best_ntreelimit]
   mae_vec[i] <- bst_tune$evaluation_log$test_mae_mean[bst_tune$best_ntreelimit]
  
}
   


     
cbind.data.frame(subsample, colsample_by_tree, rmse_vec, mae_vec)
   



     
set.seed(111111)
bst_mod_1 <- xgb.cv(data = dtrain,
              
              nfold = 5, 
              eta = 0.3, 
             max.depth = 5, 
              min_child_weight = 1, 
              gamma = 0.1,
              
              subsample = 0.8,
              colsample_bytree =  0.8, 
               
              verbose = 1, 
              nthread = 1,
              print_every_n = 20, 
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))

   

     

set.seed(111111)
bst_mod_2 <- xgb.cv(data = dtrain, 
              
              nfold = 5, 
              eta = 0.1, 
              max_depth = 5,
              min_child_weight = 1, 
              gamma = 0.1,
              
              subsample = 0.8,
              colsample_bytree =  0.8, 
              
              nrounds = 200, 
              early_stopping_rounds = 50,
               
              verbose = 1, 
              nthread = 1, 
              print_every_n = 20,
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
   

     

set.seed(111111)
bst_mod_3 <- xgb.cv(data = dtrain,
              
              nfold = 5,
              eta = 0.05, 
              max_depth = 5,
              min_child_weight = 1, 
              gamma = 0.1,
              
              subsample = 0.8,
              colsample_bytree =  0.8, 
              
              nrounds = 200, 
              early_stopping_rounds = 50,
              verbose = 1, 
              nthread = 1, 
              print_every_n = 20, # 
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
   

     

set.seed(111111)
bst_mod_4 <- xgb.cv(data = dtrain,
              
              nfold = 5, 
              eta = 0.01, 
              max_depth = 5,
              min_child_weight = 1, 
              gamma = 0.1,
              
              subsample = 0.8,
              colsample_bytree =  0.8, 
              
              nrounds = 200, 
              early_stopping_rounds = 50,
              verbose = 1,
              nthread = 1, 
              print_every_n = 20, 
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
   

     

set.seed(111111)
bst_mod_5 <- xgb.cv(data = dtrain, 
              
              nfold = 5, 
              eta = 0.005, 
              max_depth = 5,
              min_child_weight = 1, 
              gamma = 0.1,
              
              subsample = 0.8,
              colsample_bytree =  0.8, 
              
              nrounds = 200, 
              early_stopping_rounds = 50,
              verbose = 1,
              nthread = 1, 
              print_every_n = 20, 
              
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
   

     
# Extract results for model with eta = 0.3
pd1 <- cbind.data.frame(bst_mod_1$evaluation_log[,c("iter", "test_rmse_mean")], rep(0.3, nrow(bst_mod_1$evaluation_log)))
names(pd1)[3] <- "eta"
# Extract results for model with eta = 0.1
pd2 <- cbind.data.frame(bst_mod_2$evaluation_log[,c("iter", "test_rmse_mean")], rep(0.1, nrow(bst_mod_2$evaluation_log)))
names(pd2)[3] <- "eta"
# Extract results for model with eta = 0.05
pd3 <- cbind.data.frame(bst_mod_3$evaluation_log[,c("iter", "test_rmse_mean")], rep(0.05, nrow(bst_mod_3$evaluation_log)))
names(pd3)[3] <- "eta"
# Extract results for model with eta = 0.01
pd4 <- cbind.data.frame(bst_mod_4$evaluation_log[,c("iter", "test_rmse_mean")], rep(0.01, nrow(bst_mod_4$evaluation_log)))
names(pd4)[3] <- "eta"
# Extract results for model with eta = 0.005
pd5 <- cbind.data.frame(bst_mod_5$evaluation_log[,c("iter", "test_rmse_mean")], rep(0.005, nrow(bst_mod_5$evaluation_log)))
names(pd5)[3] <- "eta"
# Join datasets
plot_data <- rbind.data.frame(pd1, pd2, pd3, pd4, pd5)
# Converty ETA to factor
plot_data$eta <- as.factor(plot_data$eta)
# Plot points
g_6 <- ggplot(plot_data, aes(x = iter, y = test_rmse_mean, color = eta))+
  geom_point(alpha = 0.5) +
  theme_bw() + # Set theme
  theme(panel.grid.major = element_blank(), # Remove grid
        panel.grid.minor = element_blank(), # Remove grid
        panel.border = element_blank(), # Remove grid
        panel.background = element_blank()) + # Remove grid 
  labs(x = "Number of Trees", title = "Error Rate v Number of Trees",
       y = "Error Rate", color = "Learning \n Rate")  # Set labels
g_6
   


     
set.seed(111111)
bst_final <- xgboost(data = dtrain,
              nfold = 5, 
              eta = 0.1, 
              max_depth = 5,
              min_child_weight = 1, 
              gamma = 0.1,
              
              subsample = 0.8,
              colsample_bytree =  0.8, 
              
              nrounds = 75, 
              early_stopping_rounds = 50,
              verbose = 1, 
              nthread = 1, 
              print_every_n = 20,
              objective = "reg:squarederror", 
              eval_metric = c("rmse"),
              eval_metric = c("mae"))
   

     
predictions <- predict(bst_final, dtest)

rmse <- sqrt(mean((predictions - test_data$dafw_num_away)^2))
print(paste("RMSE:", rmse))

mae <- mean(abs(predictions - test_data$dafw_num_away))
print(paste("MAE:", mae))

rsq <- 1 - sum((predictions - test_data$dafw_num_away)^2) / sum((test_data$dafw_num_away - mean(test_data$dafw_num_away))^2)
print(paste("R-squared:", rsq))

   



predictions_original <- expm1(predictions)
actual_original <- expm1(test_data$dafw_num_away)

rmse_original <- sqrt(mean((predictions_original - actual_original)^2))
mae_original <- mean(abs(predictions_original - actual_original))

print(paste("RMSE (original scale):", rmse_original))
print(paste("MAE (original scale):", mae_original))

   

     
error_distribution <- predictions_original - actual_original
hist(error_distribution, breaks = 50, main = "Error Distribution", xlab = "Prediction Error (Days)")

   

     
library(SHAPforxgboost)
colnames(X_train_matrix) <- colnames(X_train)

X_train <- train_data[, -which(names(train_data) == "dafw_num_away")]

X_train_matrix <- as.matrix(X_train)

y_train <- as.numeric(train_data$dafw_num_away)

# SHAP Analysis (Feature Importance)
shap_values <- shap.values(xgb_model = bst_final, X_train = X_train_matrix)

shap_long <- shap.prep(shap_contrib = shap_values$shap_score, X_train = X_train_matrix)

   

     
library(dplyr)

# Compute mean absolute SHAP value for each variable
top_features <- shap_long %>%
  group_by(variable) %>%
  summarize(mean_abs = mean(abs(value))) %>%
  arrange(desc(mean_abs)) %>%
  slice_head(n = 20) %>%
  pull(variable)

# Filter the shap_long data to only include the top 15 features
shap_long_filtered <- shap_long %>%
  filter(variable %in% top_features)

# (Optional) Reset factor levels for clarity in the plot
shap_long_filtered$variable <- factor(shap_long_filtered$variable, levels = top_features)

# Plot SHAP summary with only the top features
shap.plot.summary(shap_long_filtered)

   
Naive model is better 
