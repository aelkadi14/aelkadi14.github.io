# Final Project

library(dplyr)
library(tidyverse)
library(performance)
library(ggplot2)
library(gridExtra)

nyr <- read.csv("~/Downloads/NYR.csv")
nyr <- nyr %>%
  filter(situation == "5on5") %>%
  select(season, opposingTeam, home_or_away, gameDate, 
         goalsFor, missedShotsFor, hitsFor, savedShotsOnGoalFor, 
         blockedShotAttemptsFor, mediumDangerGoalsFor, penalityMinutesFor)
nyr$shots <- nyr$blockedShotAttemptsFor + nyr$savedShotsOnGoalFor + nyr$missedShotsFor + nyr$goalsFor

# Slide 1
# Does the shot count really affect the amount of goals scored??
nyr %>%
  ggplot(aes(x = shots, y = goalsFor)) + geom_point() + 
  geom_smooth(color = "red") + 
  theme_minimal() +
  labs(title = "Shots Taken vs Goals Scored", x = "Shots Taken", y = "Goals Scored")

# Slide 2
# How do hits for correlate with penalty minutes?
data <- nyr %>%
  select(hitsFor, penalityMinutesFor)
data %>%
  group_by(hitsFor) %>%
  summarize(avg_penalty_minutes = mean(penalityMinutesFor, na.rm = TRUE)) %>%
  ggplot(aes(x = as.factor(hitsFor), y = avg_penalty_minutes)) +
  geom_bar(stat = "identity", fill = "blue") +
  theme_minimal() +
  labs(title = "Average Penalty Minutes by Hits per Game",
    x = "Hits",
    y = "Average Penalty Minutes") 

# Slide 3
# How did goals per shot in 2023 - 2024 compare to 2022 - 2023?
nyr1 <- nyr %>%
  filter(goalsFor < "6")
nyr1$year <- NA 
nyr1$year[nyr1$gameDate >= 20221011 & nyr1$gameDate<= 20230413] <- 1 
nyr1$year[nyr1$gameDate > 20230413] <- 2 
ggplot(nyr1[is.na(nyr1$year) == FALSE,]) +
  geom_boxplot(aes(x = goalsFor, y = shots, group = goalsFor)) +
  facet_wrap(~year) +
  theme_minimal() +
  labs(title = "Box Plot of Shot Count per Goals",
       x = "Goals", y = "Shots")






